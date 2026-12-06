//
//  DataContracts.swift
//  dailySteps v2
//
//  The seam between the screens (my side) and the data hooks (your side).
//
//  Screens and view models only ever talk to these protocols. The app uses the real
//  classes in Services/LiveData.swift (AppModel.live); Xcode previews use the fakes in
//  Services/Mocks/MockData.swift (AppModel.preview()).
//
//  Rules for the real implementations:
//  • Make the class `@Observable` so SwiftUI redraws when its properties change.
//  • Update published properties on the main actor.
//  • Weekdays use Calendar's numbering: 1 = Sunday ... 7 = Saturday.
//

import Foundation
import Observation

// MARK: - Protocols you implement

/// Steps from HealthKit. Your real version wraps the existing HealthManager.
protocol StepDataProviding: AnyObject {
    /// Today's live step count. Update it whenever HealthKit's observer fires.
    var todaySteps: Int { get }
    /// Daily summaries for the last `count` days, oldest first, including today.
    func recentDays(count: Int) async -> [DaySummary]
    /// Ask for Health access and start live updates. Called once the reader reaches the paper.
    func startUpdates()
}

extension StepDataProviding {
    func startUpdates() {}
}

/// Goal, rest days and goal history. Your real version uses the App Group defaults
/// (the existing "stepGoal" key) and a Core Data GoalChange entity.
protocol GoalStoring: AnyObject {
    var dailyGoal: Int { get }
    /// Weekdays that are rest days (1 = Sunday ... 7 = Saturday).
    var restWeekdays: Set<Int> { get }
    /// Every goal change, oldest first.
    var history: [GoalChangeRecord] { get }

    /// Save a new goal and append a GoalChangeRecord with `averageBefore`.
    func setGoal(_ goal: Int, averageBefore: Int?)
    func setRestWeekdays(_ weekdays: Set<Int>)
}

/// Name and onboarding state. Your real version uses the existing App Group keys
/// (the "username" key v1 used, "hasCompletedOnboarding").
protocol ProfileStoring: AnyObject {
    var name: String { get }
    var joinedDate: Date { get }
    var hasCompletedOnboarding: Bool { get }
    /// The last app version whose "What's New" page this user has seen, e.g. "2.0".
    var lastSeenWhatsNewVersion: String? { get }

    func setName(_ name: String)
    func completeOnboarding()
    func markWhatsNewSeen(version: String)
}

/// Workouts. Your real version reads and writes HKWorkout.
protocol WorkoutStoring: AnyObject {
    func recentWorkouts(days: Int) async -> [WorkoutEntry]
    func logWorkout(kind: WorkoutKind, minutes: Int, at date: Date) async throws -> WorkoutEntry
}

// MARK: - App model

/// Holds one of each data source and is passed to every screen through the environment.
@Observable
final class AppModel {
    let steps: any StepDataProviding
    let goals: any GoalStoring
    let profile: any ProfileStoring
    let workouts: any WorkoutStoring

    init(steps: any StepDataProviding,
         goals: any GoalStoring,
         profile: any ProfileStoring,
         workouts: any WorkoutStoring) {
        self.steps = steps
        self.goals = goals
        self.profile = profile
        self.workouts = workouts
    }

    /// Everything backed by fake data, for previews and until your hooks are ready.
    static func preview() -> AppModel {
        AppModel(steps: MockStepData(),
                 goals: MockGoalStore(),
                 profile: MockProfileStore(),
                 workouts: MockWorkoutStore())
    }
}
