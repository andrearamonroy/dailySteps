//
//  RumorMillStore.swift
//  dailySteps v2
//
//  Saves your Rumor Mill picks ("Will you hit your goal tomorrow?") on the phone.
//  Small and local, so it lives in the App Group defaults rather than the database.
//  Phase 2 adds everyone's votes from the server; this keeps your own.
//

import Foundation

final class RumorMillStore {
    static let shared = RumorMillStore()

    private let defaults: UserDefaults
    private let storageKey = "v2.rumorMill.predictions"

    init(defaults: UserDefaults = UserDefaults(suiteName: "group.com.andrearamonroy.dailySteps") ?? .standard) {
        self.defaults = defaults
    }

    /// true = "Obviously, yes", false = "The couch will win". Keyed by day, "2026-12-05".
    private var predictions: [String: Bool] {
        get { defaults.dictionary(forKey: storageKey) as? [String: Bool] ?? [:] }
        set { defaults.set(newValue, forKey: storageKey) }
    }

    func prediction(for date: Date) -> Bool? {
        predictions[Self.key(for: date)]
    }

    func setPrediction(_ saysYes: Bool, for date: Date) {
        var all = predictions
        all[Self.key(for: date)] = saysYes
        predictions = all
    }

    /// Every saved pick, as (day, saidYes).
    func allPredictions() -> [(date: Date, saidYes: Bool)] {
        predictions.compactMap { key, value in
            Self.date(from: key).map { (date: $0, saidYes: value) }
        }
    }

    static func key(for date: Date) -> String {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    static func date(from key: String) -> Date? {
        let pieces = key.split(separator: "-").compactMap { Int($0) }
        guard pieces.count == 3 else { return nil }
        return Calendar.current.date(from: DateComponents(year: pieces[0], month: pieces[1], day: pieces[2]))
    }
}
