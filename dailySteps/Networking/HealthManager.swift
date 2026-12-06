//
//  HealthManager.swift
//  dailySteps
//
//  Created by Andrea on 7/12/25.
//  Fixed for v2: background updates finish before iOS suspends the app, every update
//  is saved to Core Data, widget reloads are throttled, missed days are backfilled,
//  and a locked phone or a HealthKit error no longer looks like "0 steps".
//
//  The public API is unchanged, so v1 code that calls it keeps compiling:
//  stepCount, refreshTodaySteps(completion:), saveStepsForToday(stepCount:context:),
//  refreshWidget(), getSteps(from:to:completion:).
//

import Foundation
import HealthKit
import Combine
import CoreData
import WidgetKit
import UIKit

class HealthManager: ObservableObject {
    private let healthStore = HKHealthStore()
    private let sharedDefaults = UserDefaults(suiteName: "group.com.andrearamonroy.dailySteps")

    /// Today's steps. Mirrored into the App Group so the widget can read it.
    @MainActor
    @Published private(set) var stepCount: Int = 0 {
        didSet {
            guard stepCount != oldValue else { return }
            sharedDefaults?.set(stepCount, forKey: "currentStepCount")
            sharedDefaults?.set(Date(), forKey: "stepCountDate")
        }
    }

    private let goalProvider: () -> Int
    private var refreshTimer: Timer?

    /// FIX 2: reloading the widget on every step change uses up the daily reload
    /// budget iOS gives background apps, after which the widget freezes.
    /// Now: reload freely while the app is open, otherwise at most every 15 minutes,
    /// plus immediately on a new day or when the goal is reached.
    @MainActor private var lastWidgetReload: Date = .distantPast
    private let widgetReloadInterval: TimeInterval = 15 * 60

    private var currentGoal: Int { max(0, goalProvider()) }

    private var stepType: HKQuantityType? {
        HKQuantityType.quantityType(forIdentifier: .stepCount)
    }

    init(goalProvider: @escaping () -> Int) {
        self.goalProvider = goalProvider
        // FIX 3: show the last saved number first, THEN ask HealthKit.
        Task { @MainActor in self.loadInitialStepCount() }
    }

    private var hasStarted = false

    /// Asks for Health access (only shows a prompt the first time, or when new data types
    /// are added) and starts live updates. v2 calls this once the reader is past the intro
    /// or the update welcome, so the permission sheet never covers those pages.
    func start() {
        guard !hasStarted else { return }
        hasStarted = true
        guard HKHealthStore.isHealthDataAvailable(), let stepType else { return }

        Task { @MainActor in
            do {
                // v2: floors climbed feeds the "stairs" stories. Steps are still all the app needs to work.
                var readTypes: Set<HKObjectType> = [stepType]
                if let flights = HKQuantityType.quantityType(forIdentifier: .flightsClimbed) { readTypes.insert(flights) }
                try await self.healthStore.requestAuthorization(toShare: [], read: readTypes)
            } catch {
                print("steps: HealthKit authorization failed: \(error)")
                return
            }

            self.refreshTodaySteps()
            self.enableBackgroundDelivery()
            self.observeStepChanges()
            self.startPeriodicRefresh()
            self.setupAppLifecycleObservers()
            self.observeDayChanges()
            self.backfillRecentDays()
        }
    }

    // MARK: - Day changes

    private func observeDayChanges() {
        NotificationCenter.default.addObserver(
            forName: .NSCalendarDayChanged,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.stepCount = 0
                self.backfillRecentDays()
                self.reloadWidgetIfNeeded(force: true)
            }
        }
    }

    @MainActor
    private func loadInitialStepCount() {
        let savedDate = sharedDefaults?.object(forKey: "stepCountDate") as? Date ?? .distantPast
        if Calendar.current.isDateInToday(savedDate) {
            stepCount = sharedDefaults?.integer(forKey: "currentStepCount") ?? 0
        } else {
            stepCount = 0
            sharedDefaults?.set(0, forKey: "currentStepCount")
            sharedDefaults?.set(Date(), forKey: "stepCountDate")
        }
    }

    // MARK: - Foreground refresh

    private func startPeriodicRefresh() {
        refreshTimer?.invalidate()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 10.0, repeats: true) { [weak self] _ in
            self?.refreshTodaySteps()
        }
        if let timer = refreshTimer {
            RunLoop.main.add(timer, forMode: .common)
        }
    }

    private func stopPeriodicRefresh() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    private func setupAppLifecycleObservers() {
        NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refreshTodaySteps()
            self?.startPeriodicRefresh()
            Task { @MainActor in self?.backfillRecentDays() }
        }
        NotificationCenter.default.addObserver(
            forName: UIApplication.willResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.stopPeriodicRefresh()
        }
    }

    // MARK: - Refresh today

    /// Fetches today's total from HealthKit, publishes it, saves it and updates the widget.
    /// `completion` always runs (on the main thread), even when nothing changed.
    func refreshTodaySteps(completion: (() -> Void)? = nil) {
        fetchSteps(on: Date()) { [weak self] total in
            Task { @MainActor in
                defer { completion?() }
                guard let self else { return }

                // FIX 4: nil means HealthKit could not answer (most often: the phone is locked
                // and Health data is encrypted). Keep the number we have instead of showing 0.
                guard let total else { return }

                let savedDate = self.sharedDefaults?.object(forKey: "stepCountDate") as? Date ?? .distantPast
                let isNewDay = !Calendar.current.isDateInToday(savedDate)

                // A zero in the middle of a day is a hiccup, not a reset.
                if total == 0 && self.stepCount > 0 && !isNewDay { return }

                let goal = self.currentGoal
                let goalJustReached = goal > 0 && self.stepCount < goal && total >= goal

                self.stepCount = total
                self.sharedDefaults?.set(Date(), forKey: "stepCountDate")

                // FIX 5: save every update, not only when the app goes to the background.
                // Before, background updates and "goal reached" were never written to Core Data.
                self.upsertDay(date: Date(), steps: total)

                self.reloadWidgetIfNeeded(force: isNewDay || goalJustReached)
            }
        }
    }

    /// Total steps for the calendar day containing `day`.
    /// Returns nil when HealthKit can't answer, and 0 when there truly are no steps.
    private func fetchSteps(on day: Date, completion: @escaping (Int?) -> Void) {
        guard let stepType else { completion(nil); return }
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: day)
        let nextDay = calendar.date(byAdding: .day, value: 1, to: start) ?? Date()
        let predicate = HKQuery.predicateForSamples(withStart: start, end: min(nextDay, Date()), options: .strictStartDate)

        let query = HKStatisticsQuery(
            quantityType: stepType,
            quantitySamplePredicate: predicate,
            options: .cumulativeSum
        ) { _, result, error in
            if let error {
                // HealthKit reports "no samples yet" (early morning) as an error: that is a real 0.
                if let hkError = error as? HKError, hkError.code == .errorNoData {
                    completion(0)
                } else {
                    print("steps: fetch failed (phone locked?): \(error.localizedDescription)")
                    completion(nil)
                }
                return
            }
            let total = result?.sumQuantity()?.doubleValue(for: .count()) ?? 0
            completion(Int(total.rounded(.down)))
        }
        healthStore.execute(query)
    }

    // MARK: - Background delivery

    private func enableBackgroundDelivery() {
        guard let stepType else { return }
        healthStore.enableBackgroundDelivery(for: stepType, frequency: .immediate) { success, error in
            if !success {
                print("steps: background delivery failed: \(String(describing: error))")
            }
        }
    }

    private func observeStepChanges() {
        guard let stepType else { return }
        let observerQuery = HKObserverQuery(sampleType: stepType, predicate: nil) { [weak self] _, completionHandler, error in
            guard let self, error == nil else {
                completionHandler()
                return
            }
            // FIX 1: tell HealthKit we're finished only AFTER the new count is fetched and saved.
            // Before, completionHandler() ran immediately, so iOS could suspend the app mid-update.
            self.refreshTodaySteps {
                completionHandler()
            }
        }
        healthStore.execute(observerQuery)
    }

    // MARK: - Backfill

    /// FIX 6: re-reads the last 7 days from HealthKit and corrects Core Data.
    /// Before, yesterday was only checked if the app happened to be running at midnight,
    /// so days finished in the background could stay "goal not reached" forever.
    /// Days with zero steps are skipped so existing streak behavior doesn't change.
    @MainActor
    func backfillRecentDays(days: Int = 7) {
        guard let stepType else { return }
        let calendar = Calendar.current
        let todayStart = calendar.startOfDay(for: Date())
        guard let start = calendar.date(byAdding: .day, value: -days, to: todayStart) else { return }

        let query = HKStatisticsCollectionQuery(
            quantityType: stepType,
            quantitySamplePredicate: HKQuery.predicateForSamples(withStart: start, end: todayStart, options: .strictStartDate),
            options: .cumulativeSum,
            anchorDate: start,
            intervalComponents: DateComponents(day: 1)
        )
        query.initialResultsHandler = { [weak self] _, results, error in
            guard let self, let results, error == nil else { return }
            var totals: [(date: Date, steps: Int)] = []
            results.enumerateStatistics(from: start, to: todayStart) { statistics, _ in
                let steps = Int((statistics.sumQuantity()?.doubleValue(for: .count()) ?? 0).rounded(.down))
                if steps > 0 { totals.append((statistics.startDate, steps)) }
            }
            Task { @MainActor in
                for entry in totals {
                    self.upsertDay(date: entry.date, steps: entry.steps)
                }
                self.reloadWidgetIfNeeded(force: true)
            }
        }
        healthStore.execute(query)
    }

    // MARK: - Core Data

    /// Creates or updates the `Day` row for `date`. A day that reached the goal stays reached.
    @MainActor
    private func upsertDay(date: Date, steps: Int, context: NSManagedObjectContext? = nil) {
        let context = context ?? PersistenceController.shared.container.viewContext
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: date)
        guard let nextDay = calendar.date(byAdding: .day, value: 1, to: dayStart) else { return }

        let request: NSFetchRequest<Day> = Day.fetchRequest()
        request.fetchLimit = 1
        request.predicate = NSPredicate(format: "date >= %@ AND date < %@", dayStart as NSDate, nextDay as NSDate)

        do {
            let day: Day
            if let existing = try context.fetch(request).first {
                day = existing
            } else {
                day = Day(context: context)
                day.date = dayStart
            }
            if day.stepCount != Int64(steps) {
                day.stepCount = Int64(steps)
            }
            let goal = currentGoal
            if goal > 0 && steps >= goal && !day.didSteps {
                day.didSteps = true
            }
            if context.hasChanges {
                try context.save()
            }
        } catch {
            print("steps: failed to save day: \(error)")
        }
    }

    /// Saves today's count to Core Data now.
    @MainActor
    func saveStepsForToday(stepCount: Int, context: NSManagedObjectContext) {
        upsertDay(date: Date(), steps: stepCount, context: context)
    }

    // MARK: - Widget

    @MainActor
    private func reloadWidgetIfNeeded(force: Bool = false) {
        let appIsOpen = UIApplication.shared.applicationState == .active
        let waitedLongEnough = Date().timeIntervalSince(lastWidgetReload) >= widgetReloadInterval
        guard force || appIsOpen || waitedLongEnough else { return }
        lastWidgetReload = Date()
        WidgetCenter.shared.reloadAllTimelines()  // v2: the paper widgets too
    }

    func refreshWidget() {
        WidgetCenter.shared.reloadAllTimelines()  // v2: the paper widgets too
    }

    deinit {
        refreshTimer?.invalidate()
        NotificationCenter.default.removeObserver(self)
    }
}

// MARK: - Steps for any date range

extension HealthManager {
    func getSteps(from startDate: Date, to endDate: Date, completion: @escaping (Int) -> Void) {
        guard let stepType else {
            completion(0)
            return
        }
        let predicate = HKQuery.predicateForSamples(withStart: startDate, end: endDate, options: .strictStartDate)
        let query = HKStatisticsQuery(
            quantityType: stepType,
            quantitySamplePredicate: predicate,
            options: .cumulativeSum
        ) { _, result, error in
            if let error {
                print("steps: range fetch failed: \(error.localizedDescription)")
                completion(0)
                return
            }
            let steps = result?.sumQuantity()?.doubleValue(for: .count()) ?? 0
            completion(Int(steps.rounded(.down)))
        }
        healthStore.execute(query)
    }
}
