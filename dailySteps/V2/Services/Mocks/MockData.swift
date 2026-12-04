//
//  MockData.swift
//  dailySteps v2
//
//  Fake data sources with the same numbers as the design mockups.
//  Used by previews, and by the app until the real hooks replace them.
//

import Foundation
import Observation

@Observable
final class MockStepData: StepDataProviding {
    var todaySteps: Int = 3_208

    /// Last 30 days, oldest first. Yesterday is 9,412 to match the mockup front page.
    private let lastThirty: [Int] = [
        6_200, 9_100, 8_400, 4_300, 7_800, 8_900, 10_200, 6_900, 8_100, 8_600,
        9_300, 8_800, 9_900, 14_203, 11_200, 8_700, 8_300, 5_100, 7_400, 4_100,
        8_800, 9_600, 6_500, 7_210, 6_102, 11_830, 7_455, 7_112, 9_412, 3_208
    ]

    func recentDays(count: Int) async -> [DaySummary] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        // Older days for the goal history chart: a gentle, repeatable pattern.
        let olderCount: Int = max(0, count - lastThirty.count)
        let older: [Int] = (0..<olderCount).map { index in 5_600 + (index * 1_237) % 2_600 + index * 12 }
        let values: [Int] = Array((older + lastThirty).suffix(count))
        return values.enumerated().map { index, steps in
            let date = calendar.date(byAdding: .day, value: index - (values.count - 1), to: today) ?? today
            let isYesterday = index == values.count - 2
            return DaySummary(
                date: date,
                steps: steps,
                flights: isYesterday ? 2 : index % 3,
                lateNightSteps: isYesterday ? 47 : 0,
                longestStillMinutes: isYesterday ? 125 : 60
            )
        }
    }
}

@Observable
final class MockGoalStore: GoalStoring {
    var dailyGoal: Int = 8_000
    var restWeekdays: Set<Int> = [1]
    var history: [GoalChangeRecord]

    init() {
        let calendar = Calendar.current
        let now = Date()
        func daysAgo(_ n: Int) -> Date { calendar.date(byAdding: .day, value: -n, to: now) ?? now }
        history = [
            GoalChangeRecord(id: UUID(), date: daysAgo(88), oldGoal: nil, newGoal: 6_000, averageBefore: nil),
            GoalChangeRecord(id: UUID(), date: daysAgo(67), oldGoal: 6_000, newGoal: 7_000, averageBefore: 6_400),
            GoalChangeRecord(id: UUID(), date: daysAgo(39), oldGoal: 7_000, newGoal: 6_500, averageBefore: 6_100),
            GoalChangeRecord(id: UUID(), date: daysAgo(18), oldGoal: 6_500, newGoal: 8_000, averageBefore: 7_925)
        ]
    }

    func setGoal(_ goal: Int, averageBefore: Int?) {
        guard goal != dailyGoal else { return }
        history.append(GoalChangeRecord(id: UUID(), date: Date(), oldGoal: dailyGoal, newGoal: goal, averageBefore: averageBefore))
        dailyGoal = goal
    }

    func setRestWeekdays(_ weekdays: Set<Int>) {
        restWeekdays = weekdays
    }
}

@Observable
final class MockProfileStore: ProfileStoring, DebugReplayable {
    // Onboarding state is remembered between launches, so the intro and the
    // update welcome behave like the real app while testing.
    private static let defaults = UserDefaults.standard
    private static let onboardedKey = "v2.mock.hasCompletedOnboarding"
    private static let whatsNewKey = "v2.mock.lastSeenWhatsNewVersion"

    var name: String = "Andrea"
    var joinedDate: Date = Calendar.current.date(byAdding: .month, value: -3, to: Date()) ?? Date()
    var hasCompletedOnboarding: Bool = MockProfileStore.defaults.object(forKey: MockProfileStore.onboardedKey) as? Bool ?? true
    var lastSeenWhatsNewVersion: String? = MockProfileStore.defaults.string(forKey: MockProfileStore.whatsNewKey)

    func setName(_ name: String) { self.name = name }

    func completeOnboarding() {
        hasCompletedOnboarding = true
        Self.defaults.set(true, forKey: Self.onboardedKey)
    }

    func markWhatsNewSeen(version: String) {
        lastSeenWhatsNewVersion = version
        Self.defaults.set(version, forKey: Self.whatsNewKey)
    }

    /// Debug only: replay the intro as a brand-new user, or the update welcome as a v1 user.
    func replay(asNewUser: Bool) {
        lastSeenWhatsNewVersion = nil
        Self.defaults.removeObject(forKey: Self.whatsNewKey)
        hasCompletedOnboarding = !asNewUser
        Self.defaults.set(!asNewUser, forKey: Self.onboardedKey)
    }
}

@Observable
final class MockWorkoutStore: WorkoutStoring {
    private var entries: [WorkoutEntry]

    init() {
        let calendar = Calendar.current
        let now = Date()
        func daysAgo(_ n: Int) -> Date { calendar.date(byAdding: .day, value: -n, to: now) ?? now }
        entries = [
            WorkoutEntry(id: UUID(), date: daysAgo(1), kind: .run, minutes: 25),
            WorkoutEntry(id: UUID(), date: daysAgo(3), kind: .bike, minutes: 50),
            WorkoutEntry(id: UUID(), date: daysAgo(4), kind: .strength, minutes: 45),
            WorkoutEntry(id: UUID(), date: daysAgo(6), kind: .swim, minutes: 35)
        ]
    }

    func recentWorkouts(days: Int) async -> [WorkoutEntry] {
        let cutoff = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()
        return entries.filter { $0.date >= cutoff }.sorted { $0.date > $1.date }
    }

    func logWorkout(kind: WorkoutKind, minutes: Int, at date: Date) async throws -> WorkoutEntry {
        let entry = WorkoutEntry(id: UUID(), date: date, kind: kind, minutes: minutes)
        entries.append(entry)
        return entry
    }
}
