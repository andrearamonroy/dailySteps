//
//  GoalViewModel.swift
//  dailySteps v2
//
//  Page A2, The Editor's Desk: pick a daily goal and approve it for print.
//

import Foundation
import Observation

@Observable
@MainActor
final class GoalViewModel {
    struct Preset: Identifiable, Hashable {
        let steps: Int
        let name: String
        var id: Int { steps }
    }

    static let presets: [Preset] = [
        Preset(steps: 5_000, name: "Morning Edition, easy stroll"),
        Preset(steps: 8_000, name: "Daily Edition, steady"),
        Preset(steps: 10_000, name: "Sunday Edition, classic"),
        Preset(steps: 12_500, name: "Special Edition, big day")
    ]

    static let step = 500
    static let range = 1_000...30_000

    private let model: AppModel

    /// The goal being edited. Saved only when approved.
    var draftGoal: Int
    private(set) var isApproved = false
    private(set) var lastWeekAverage: Int?
    private(set) var twoWeekAverage: Int?

    init(model: AppModel) {
        self.model = model
        self.draftGoal = model.goals.dailyGoal
    }

    func load() async {
        let days = await model.steps.recentDays(count: 15)
        let completed = days.dropLast()                     // leave out today, it isn't finished
        lastWeekAverage = Self.average(completed.suffix(7).map(\.steps))
        twoWeekAverage = Self.average(completed.suffix(14).map(\.steps))
    }

    // MARK: - Editing

    var currentGoal: Int { model.goals.dailyGoal }
    var hasChanges: Bool { draftGoal != currentGoal }

    func decrease() { set(draftGoal - Self.step) }
    func increase() { set(draftGoal + Self.step) }
    func choose(_ preset: Preset) { set(preset.steps) }
    func usePipSuggestion() { if let pipSuggestion { set(pipSuggestion) } }

    private func set(_ value: Int) {
        draftGoal = min(Self.range.upperBound, max(Self.range.lowerBound, value))
        isApproved = false
    }

    /// Saves the goal and writes a goal-history record with the 2-week average.
    func approve() {
        model.goals.setGoal(draftGoal, averageBefore: twoWeekAverage)
        isApproved = true
    }

    /// Closes the "Goal Approved" pop-up and stays on the page.
    func dismissApproval() {
        isApproved = false
    }

    // MARK: - Display

    /// How many type columns the goal takes (one per 1,000 steps), capped for layout.
    var columnCount: Int {
        let columns: Int = Int((Double(draftGoal) / 1_000).rounded(.up))
        return min(16, max(1, columns))
    }

    var columnsText: String {
        let columns = Int((Double(draftGoal) / 1_000).rounded(.up))
        let comicAt = (draftGoal / 2).formatted()
        return "\(columns) columns of type to fill. The comic goes to print at \(comicAt) steps."
    }

    /// Last week's average rounded up to the next 500: a small stretch.
    var pipSuggestion: Int? {
        guard let average = lastWeekAverage, average > 0 else { return nil }
        let rounded = Int((Double(average) / Double(Self.step)).rounded(.up)) * Self.step
        return min(Self.range.upperBound, max(Self.range.lowerBound, rounded))
    }

    var pipNote: String {
        guard let average = lastWeekAverage, let suggestion = pipSuggestion else {
            return "Pip's tip: start a little easy. A goal you hit most days beats a big one you miss."
        }
        return "You averaged \(average.formatted()) steps last week, so \(suggestion.formatted()) is a small, friendly stretch."
    }

    private static func average(_ values: [Int]) -> Int? {
        let walked = values.filter { $0 > 0 }
        guard !walked.isEmpty else { return nil }
        return walked.reduce(0, +) / walked.count
    }
}
