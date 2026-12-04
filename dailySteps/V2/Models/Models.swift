//
//  Models.swift
//  dailySteps v2
//
//  Plain data types shared by screens, view models and the data hooks.
//

import Foundation

// MARK: - Models

/// One calendar day of walking.
struct DaySummary: Identifiable, Hashable {
    var id: Date { date }
    /// Start of the day, in the user's calendar.
    let date: Date
    let steps: Int
    /// Floors climbed, from HealthKit (.flightsClimbed). 0 if unknown.
    var flights: Int = 0
    /// Steps between 10 PM and 4 AM. Feeds "Midnight Rendezvous" style gossip.
    var lateNightSteps: Int = 0
    /// Longest stretch, in minutes, between 9 AM and 9 PM with fewer than 50 steps.
    var longestStillMinutes: Int = 0
}

/// One change of the daily goal, for the goal history chart and log.
struct GoalChangeRecord: Identifiable, Hashable {
    enum Direction: String, Hashable { case first, up, down }

    let id: UUID
    let date: Date
    let oldGoal: Int?
    let newGoal: Int
    /// Average daily steps over the 14 days before the change.
    let averageBefore: Int?

    var direction: Direction {
        guard let oldGoal else { return .first }
        return newGoal >= oldGoal ? .up : .down
    }
}

enum WorkoutKind: String, CaseIterable, Identifiable, Hashable {
    case walk, run, bike, strength, yoga, swim
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

struct WorkoutEntry: Identifiable, Hashable {
    let id: UUID
    let date: Date
    let kind: WorkoutKind
    let minutes: Int
}
