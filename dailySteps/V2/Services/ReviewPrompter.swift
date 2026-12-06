//
//  ReviewPrompter.swift
//  dailySteps v2
//
//  When to ask for an App Store rating: on a happy moment (today's goal just printed),
//  only after the reader has hit their goal on 3 different days, and at most once every
//  120 days. iOS itself also limits the prompt to 3 times a year.
//

import Foundation

enum ReviewPrompter {
    private static let defaults = UserDefaults.standard
    private static let lastGoalDayKey = "v2.review.lastGoalDay"
    private static let goalDaysKey = "v2.review.goalDays"
    private static let lastAskedKey = "v2.review.lastAsked"

    /// Call whenever today's goal is reached. Returns true when it's a good moment to ask.
    static func goalReachedToday() -> Bool {
        let today = RumorMillStore.key(for: Date())
        guard defaults.string(forKey: lastGoalDayKey) != today else { return false }
        defaults.set(today, forKey: lastGoalDayKey)

        let goalDays = defaults.integer(forKey: goalDaysKey) + 1
        defaults.set(goalDays, forKey: goalDaysKey)
        guard goalDays >= 3 else { return false }

        if let lastAsked = defaults.object(forKey: lastAskedKey) as? Date,
           Date().timeIntervalSince(lastAsked) < 120 * 24 * 60 * 60 {
            return false
        }
        defaults.set(Date(), forKey: lastAskedKey)
        return true
    }
}
