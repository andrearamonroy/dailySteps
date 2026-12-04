//
//  GossipViewModel.swift
//  dailySteps v2
//
//  Page D2, The Gossip Column: the day's exclusive, a blind item and the Rumor Mill.
//

import Foundation
import Observation

@Observable
@MainActor
final class GossipViewModel {
    let edition: Edition?

    private let model: AppModel
    private let store: RumorMillStore
    private(set) var days: [DaySummary] = []
    private(set) var tomorrowPick: Bool?
    /// True right after a vote, to show the "Vote Filed" popup.
    private(set) var showsVoteFiled = false

    init(model: AppModel, edition: Edition?, store: RumorMillStore = .shared) {
        self.model = model
        self.edition = edition
        self.store = store
        self.tomorrowPick = store.prediction(for: Self.tomorrow)
    }

    func load() async {
        days = await model.steps.recentDays(count: 60)
    }

    // MARK: - Exclusive

    var headline: String { edition?.gossip.headline ?? "Shoe Drama!" }
    var tagline: String { edition?.gossip.tagline ?? "" }
    var body: String { edition?.gossip.body ?? "" }

    var datelineDate: String {
        Date().formatted(.dateTime.month(.abbreviated).day())
    }

    // MARK: - Blind item

    var blindItem: String {
        let calendar = Calendar.current
        let recent = calendar.date(byAdding: .day, value: -45, to: Date()) ?? Date()
        if let lowered = model.goals.history.last(where: { $0.direction == .down && $0.date >= recent }),
           let old = lowered.oldGoal {
            return "Which local walker set a \(old.formatted())-step goal, then quietly changed it to \(lowered.newGoal.formatted())? Pip knows. Pip always knows."
        }
        if let favorite = bestWeekdayName {
            return "Which local walker saves their best walks for \(favorite)s? Sources say it's no coincidence."
        }
        return "Which local walker has been eyeing the long way home? Pip is watching the corner."
    }

    private var bestWeekdayName: String? {
        let calendar = Calendar.current
        var totals: [Int: (sum: Int, count: Int)] = [:]
        for day in days.dropLast() where day.steps > 0 {
            let weekday = calendar.component(.weekday, from: day.date)
            let current = totals[weekday] ?? (0, 0)
            totals[weekday] = (current.sum + day.steps, current.count + 1)
        }
        let averages: [(weekday: Int, average: Int)] = totals
            .filter { $0.value.count >= 2 }
            .map { (weekday: $0.key, average: $0.value.sum / $0.value.count) }
        guard let weekday = averages.max(by: { $0.average < $1.average })?.weekday else { return nil }
        return calendar.weekdaySymbols[weekday - 1]
    }

    // MARK: - Rumor Mill

    private static var tomorrow: Date {
        Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: Date())) ?? Date()
    }

    var question: String {
        "Sources are split: will you hit \(model.goals.dailyGoal.formatted()) steps tomorrow?"
    }

    func vote(saysYes: Bool) {
        store.setPrediction(saysYes, for: Self.tomorrow)
        tomorrowPick = saysYes
        showsVoteFiled = true
    }

    func dismissVoteFiled() {
        showsVoteFiled = false
    }

    var pickText: String? {
        guard let pick = tomorrowPick else { return nil }
        return pick ? "Your pick: Obviously, yes" : "Your pick: The couch will win"
    }

    var pickReply: String? {
        guard let pick = tomorrowPick else { return nil }
        return pick
            ? "Pip admires your confidence. Results run in tomorrow's paper."
            : "Pip respects your honesty. The couch is thrilled. Results run in tomorrow's paper."
    }

    /// How yesterday's pick turned out, if you made one.
    var yesterdayResult: (title: String, detail: String)? {
        let calendar = Calendar.current
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: Date())),
              let saidYes = store.prediction(for: yesterday),
              let day = days.first(where: { calendar.isDate($0.date, inSameDayAs: yesterday) }) else { return nil }
        let goal = model.goals.dailyGoal
        let hit = day.steps >= goal
        let steps = day.steps.formatted()
        switch (saidYes, hit) {
        case (true, true): return ("Rumor Confirmed!", "You said yes, and you walked \(steps) steps.")
        case (true, false): return ("Rumor Busted", "You said yes, but the couch won with \(steps) steps.")
        case (false, true): return ("Plot Twist!", "You bet on the couch, then walked \(steps) steps anyway.")
        case (false, false): return ("Called It", "You predicted a couch day, and the couch delivered.")
        }
    }

    /// "Your record: 3 of 4 right", counting picks for days that are over.
    var recordText: String? {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let goal = model.goals.dailyGoal
        var right = 0, total = 0
        for pick in store.allPredictions() where pick.date < today {
            guard let day = days.first(where: { calendar.isDate($0.date, inSameDayAs: pick.date) }) else { continue }
            total += 1
            if (day.steps >= goal) == pick.saidYes { right += 1 }
        }
        guard total > 0 else { return nil }
        return "Your record: \(right) of \(total) right"
    }
}
