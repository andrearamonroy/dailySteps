//
//  LiveData.swift
//  dailySteps v2
//
//  The real data hooks behind the four protocols in DataContracts.swift.
//  They sit on top of what v1 already stores, so updating users keep everything:
//
//  • Steps:   HealthManager (live count) + HealthKit daily totals, with the Core Data
//             `Day` rows as a fallback when the phone is locked.
//  • Goal:    the App Group "stepGoal" key (same as v1), rest days and goal history
//             in the App Group. v1's goal history ("stepGoalHistoryKey") is copied over once.
//  • Profile: the App Group "username" and the standard "hasCompletedOnboarding" (same as v1).
//
//  Previews still use the fakes in Mocks/MockData.swift.
//

import Foundation
import Observation
import HealthKit
import CoreData
import Combine
import WidgetKit

enum SharedStore {
    static let defaults = UserDefaults(suiteName: "group.com.andrearamonroy.dailySteps") ?? .standard
}

/// Debug builds: lets the Me page replay the intro or the update welcome.
protocol DebugReplayable: AnyObject {
    func replay(asNewUser: Bool)
}

// MARK: - Steps

@Observable
final class LiveStepData: StepDataProviding {
    private(set) var todaySteps: Int = 0

    @ObservationIgnored let health: HealthManager
    @ObservationIgnored private let healthStore = HKHealthStore()
    @ObservationIgnored private var cancellable: AnyCancellable?

    init() {
        let defaults = SharedStore.defaults
        health = HealthManager(goalProvider: { LiveGoalStore.savedGoal(in: defaults) })

        // Show the last saved number right away, before HealthKit answers.
        if let savedDate = defaults.object(forKey: "stepCountDate") as? Date,
           Calendar.current.isDateInToday(savedDate) {
            todaySteps = defaults.integer(forKey: "currentStepCount")
        }

        // Readers who already finished the intro (or the update welcome) start right away,
        // so HealthKit's background updates work even when iOS wakes the app in the background.
        // Everyone else starts when they reach the paper (see V2RootView).
        let local = UserDefaults.standard
        if local.bool(forKey: "hasCompletedOnboarding"),
           local.string(forKey: "v2.lastSeenWhatsNewVersion") == WhatsNew.version {
            health.start()
        }

        Task { @MainActor [weak self] in
            guard let self else { return }
            self.cancellable = self.health.$stepCount
                .removeDuplicates()
                .sink { [weak self] steps in self?.todaySteps = steps }
        }
    }

    func startUpdates() {
        health.start()
    }

    func recentDays(count: Int) async -> [DaySummary] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let dayCount: Int = max(1, count)
        guard let start = calendar.date(byAdding: .day, value: -(dayCount - 1), to: today) else { return [] }

        let now = Date()
        async let healthSteps = totals(.stepCount, unit: .count(), from: start, to: now, every: DateComponents(day: 1))
        async let healthFlights = totals(.flightsClimbed, unit: .count(), from: start, to: now, every: DateComponents(day: 1))
        async let hourlySteps = totals(.stepCount, unit: .count(), from: start, to: now, every: DateComponents(hour: 1))
        let fromHealth: [Date: Int] = await healthSteps ?? [:]
        let flights: [Date: Int] = await healthFlights ?? [:]
        let hours: [Date: Int] = await hourlySteps ?? [:]
        let fromSaved: [Date: Int] = await savedTotals(from: start)
        let live: Int = todaySteps

        return (0..<dayCount).compactMap { offset -> DaySummary? in
            guard let date = calendar.date(byAdding: .day, value: offset, to: start) else { return nil }
            var steps: Int = max(fromHealth[date] ?? 0, fromSaved[date] ?? 0)
            if date == today { steps = max(steps, live) }
            let shape = Self.dayShape(for: date, hours: hours, isToday: date == today)
            return DaySummary(date: date,
                              steps: steps,
                              flights: flights[date] ?? 0,
                              lateNightSteps: steps > 0 ? shape.lateNight : 0,
                              longestStillMinutes: steps > 0 ? shape.stillMinutes : 0)
        }
    }

    /// From one day's hourly steps: steps late at night (10 PM to midnight and midnight to 4 AM)
    /// and the longest stretch between 9 AM and 9 PM with fewer than 50 steps an hour.
    private static func dayShape(for day: Date, hours: [Date: Int], isToday: Bool) -> (lateNight: Int, stillMinutes: Int) {
        let calendar = Calendar.current
        func steps(atHour hour: Int) -> Int? {
            guard let time = calendar.date(byAdding: .hour, value: hour, to: day) else { return nil }
            return hours[time]
        }
        let lateHours = [0, 1, 2, 3, 22, 23]
        let lateNight: Int = lateHours.compactMap { steps(atHour: $0) }.reduce(0, +)

        // Today only counts hours that are already over.
        let currentHour: Int = calendar.component(.hour, from: Date())
        let lastHour: Int = isToday ? min(20, currentHour - 1) : 20
        var longest = 0, run = 0
        if lastHour >= 9 {
            for hour in 9...lastHour {
                if (steps(atHour: hour) ?? 0) < 50 { run += 1; longest = max(longest, run) } else { run = 0 }
            }
        }
        return (lateNight, longest * 60)
    }

    /// Totals from HealthKit for each day (or hour), keyed by the start of that day (or hour).
    /// nil if HealthKit can't answer (no permission, or the phone is locked).
    private func totals(_ identifier: HKQuantityTypeIdentifier, unit: HKUnit, from start: Date, to end: Date,
                        every interval: DateComponents) async -> [Date: Int]? {
        guard HKHealthStore.isHealthDataAvailable(),
              let quantityType = HKQuantityType.quantityType(forIdentifier: identifier) else { return nil }
        let byDay = interval.day != nil

        return await withCheckedContinuation { continuation in
            let query = HKStatisticsCollectionQuery(
                quantityType: quantityType,
                quantitySamplePredicate: HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate),
                options: .cumulativeSum,
                anchorDate: start,
                intervalComponents: interval
            )
            query.initialResultsHandler = { _, results, error in
                guard let results, error == nil else {
                    continuation.resume(returning: nil)
                    return
                }
                let calendar = Calendar.current
                var totals: [Date: Int] = [:]
                results.enumerateStatistics(from: start, to: end) { statistics, _ in
                    let value: Double = statistics.sumQuantity()?.doubleValue(for: unit) ?? 0
                    let key: Date = byDay ? calendar.startOfDay(for: statistics.startDate) : statistics.startDate
                    totals[key] = Int(value.rounded(.down))
                }
                continuation.resume(returning: totals)
            }
            healthStore.execute(query)
        }
    }

    /// Daily totals saved in Core Data by HealthManager, keyed by start of day.
    private func savedTotals(from start: Date) async -> [Date: Int] {
        await MainActor.run {
            let context = PersistenceController.shared.container.viewContext
            let request: NSFetchRequest<Day> = Day.fetchRequest()
            request.predicate = NSPredicate(format: "date >= %@", start as NSDate)
            let rows: [Day] = (try? context.fetch(request)) ?? []
            let calendar = Calendar.current
            var totals: [Date: Int] = [:]
            for row in rows {
                guard let date = row.date else { continue }
                let key = calendar.startOfDay(for: date)
                totals[key] = max(totals[key] ?? 0, Int(row.stepCount))
            }
            return totals
        }
    }
}

// MARK: - Goal, rest days, goal history

@Observable
final class LiveGoalStore: GoalStoring {
    private(set) var dailyGoal: Int
    private(set) var restWeekdays: Set<Int>
    private(set) var history: [GoalChangeRecord]

    @ObservationIgnored private let defaults = SharedStore.defaults

    private static let goalKey = "stepGoal"                    // same key as v1
    private static let restDaysKey = "v2.restWeekdays"
    private static let historyKey = "v2.goalHistory"
    private static let v1HistoryKey = "stepGoalHistoryKey"     // v1 kept this in UserDefaults.standard

    /// v1's default goal was 10,000 when nothing was saved.
    static func savedGoal(in defaults: UserDefaults) -> Int {
        let saved = defaults.object(forKey: goalKey)
        if let value = saved as? Int { return value }
        if let value = saved as? Double { return Int(value) }
        return 10_000
    }

    init() {
        dailyGoal = Self.savedGoal(in: defaults)
        let savedRest: [Int] = defaults.array(forKey: Self.restDaysKey) as? [Int] ?? []
        restWeekdays = Set(savedRest)
        history = []
        history = loadHistory()
    }

    func setGoal(_ goal: Int, averageBefore: Int?) {
        guard goal != dailyGoal || history.isEmpty else { return }
        let record = GoalChangeRecord(id: UUID(), date: Date(),
                                      oldGoal: history.isEmpty ? nil : dailyGoal,
                                      newGoal: goal, averageBefore: averageBefore)
        history.append(record)
        dailyGoal = goal
        defaults.set(goal, forKey: Self.goalKey)
        saveHistory()
        WidgetCenter.shared.reloadAllTimelines()
    }

    func setRestWeekdays(_ weekdays: Set<Int>) {
        restWeekdays = weekdays
        defaults.set(weekdays.sorted(), forKey: Self.restDaysKey)
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: Storage

    private struct StoredChange: Codable {
        let id: UUID
        let date: Date
        let oldGoal: Int?
        let newGoal: Int
        let averageBefore: Int?
    }

    /// The shape v1's StepGoalHistoryManager saved.
    private struct V1Change: Codable {
        let id: UUID
        let date: Date
        let stepGoal: Int
    }

    private func loadHistory() -> [GoalChangeRecord] {
        if let data = defaults.data(forKey: Self.historyKey),
           let stored = try? JSONDecoder().decode([StoredChange].self, from: data) {
            return stored.map {
                GoalChangeRecord(id: $0.id, date: $0.date, oldGoal: $0.oldGoal, newGoal: $0.newGoal, averageBefore: $0.averageBefore)
            }
        }

        // First v2 launch: bring over v1's history once.
        var records: [GoalChangeRecord] = []
        if let data = UserDefaults.standard.data(forKey: Self.v1HistoryKey),
           let old = try? JSONDecoder().decode([V1Change].self, from: data) {
            var previous: Int? = nil
            for change in old.sorted(by: { $0.date < $1.date }) where change.stepGoal != previous {
                records.append(GoalChangeRecord(id: change.id, date: change.date, oldGoal: previous,
                                                newGoal: change.stepGoal, averageBefore: nil))
                previous = change.stepGoal
            }
        }
        // A v1 user who never changed their goal still gets a starting point on the chart.
        if records.isEmpty, defaults.object(forKey: Self.goalKey) != nil {
            records.append(GoalChangeRecord(id: UUID(), date: Date(), oldGoal: nil, newGoal: dailyGoal, averageBefore: nil))
        }
        history = records
        if !records.isEmpty { saveHistory() }
        return records
    }

    private func saveHistory() {
        let stored = history.map {
            StoredChange(id: $0.id, date: $0.date, oldGoal: $0.oldGoal, newGoal: $0.newGoal, averageBefore: $0.averageBefore)
        }
        if let data = try? JSONEncoder().encode(stored) {
            defaults.set(data, forKey: Self.historyKey)
        }
    }
}

// MARK: - Profile

@Observable
final class LiveProfileStore: ProfileStoring, DebugReplayable {
    private(set) var name: String
    private(set) var joinedDate: Date
    private(set) var hasCompletedOnboarding: Bool
    private(set) var lastSeenWhatsNewVersion: String?

    @ObservationIgnored private let shared = SharedStore.defaults
    @ObservationIgnored private let local = UserDefaults.standard

    private static let nameKey = "username"                     // same key as v1 (App Group)
    private static let onboardedKey = "hasCompletedOnboarding"  // same key as v1 (standard)
    private static let joinedKey = "v2.joinedDate"
    private static let whatsNewKey = "v2.lastSeenWhatsNewVersion"

    init() {
        name = shared.string(forKey: Self.nameKey) ?? ""
        hasCompletedOnboarding = local.bool(forKey: Self.onboardedKey)
        lastSeenWhatsNewVersion = local.string(forKey: Self.whatsNewKey)

        if let saved = local.object(forKey: Self.joinedKey) as? Date {
            joinedDate = saved
        } else {
            // Updating users: the first day they have on record. New users: today.
            let joined = Self.firstRecordedDay() ?? Date()
            joinedDate = joined
            local.set(joined, forKey: Self.joinedKey)
        }
    }

    func setName(_ name: String) {
        self.name = name
        shared.set(name, forKey: Self.nameKey)
    }

    func completeOnboarding() {
        hasCompletedOnboarding = true
        local.set(true, forKey: Self.onboardedKey)
    }

    func markWhatsNewSeen(version: String) {
        lastSeenWhatsNewVersion = version
        local.set(version, forKey: Self.whatsNewKey)
    }

    func replay(asNewUser: Bool) {
        lastSeenWhatsNewVersion = nil
        local.removeObject(forKey: Self.whatsNewKey)
        hasCompletedOnboarding = !asNewUser
        local.set(!asNewUser, forKey: Self.onboardedKey)
    }

    private static func firstRecordedDay() -> Date? {
        let context = PersistenceController.shared.container.viewContext
        let request: NSFetchRequest<Day> = Day.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(key: "date", ascending: true)]
        request.fetchLimit = 1
        return (try? context.fetch(request))?.first?.date
    }
}

// MARK: - App model

extension AppModel {
    /// The real app. Created once at launch (see dailyStepsApp) so HealthKit's
    /// background updates are set up even when iOS wakes the app in the background.
    static let live = AppModel(steps: LiveStepData(),
                               goals: LiveGoalStore(),
                               profile: LiveProfileStore(),
                               workouts: MockWorkoutStore())
}
