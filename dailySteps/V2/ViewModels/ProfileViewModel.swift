//
//  ProfileViewModel.swift
//  dailySteps v2
//
//  The Me tab: Press Pass, current goal, rest days and goal history.
//

import Foundation
import Observation

@Observable
@MainActor
final class ProfileViewModel {
    struct WeekPoint: Identifiable, Hashable {
        let start: Date
        let average: Int
        var id: Date { start }
    }

    struct GoalPoint: Identifiable, Hashable {
        let date: Date
        let goal: Int
        var id: Date { date }
    }

    private let model: AppModel
    private(set) var weeks: [WeekPoint] = []

    init(model: AppModel) {
        self.model = model
    }

    /// Loads about 13 weeks of steps and groups them into weekly averages.
    func load() async {
        let days = await model.steps.recentDays(count: 91)
        let finished = days.dropLast()                     // today isn't over yet
        let calendar = Calendar.current
        var byWeek: [Date: [Int]] = [:]
        for day in finished where day.steps > 0 {
            guard let weekStart = calendar.dateInterval(of: .weekOfYear, for: day.date)?.start else { continue }
            byWeek[weekStart, default: []].append(day.steps)
        }
        weeks = byWeek
            .map { start, values in WeekPoint(start: start, average: values.reduce(0, +) / max(values.count, 1)) }
            .sorted { $0.start < $1.start }
    }

    // MARK: - Press Pass

    var name: String {
        let trimmed = model.profile.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Staff Walker" : trimmed
    }

    var initials: String {
        let letters = name.split(separator: " ").prefix(2).compactMap(\.first)
        return letters.isEmpty ? "P" : String(letters).uppercased()
    }

    var sinceText: String {
        "Staff Walker since \(model.profile.joinedDate.formatted(.dateTime.month(.abbreviated).year()))"
    }

    var frontPagesText: String {
        let calendar = Calendar.current
        let days = calendar.dateComponents([.day],
                                           from: calendar.startOfDay(for: model.profile.joinedDate),
                                           to: calendar.startOfDay(for: Date())).day ?? 0
        let pages = max(1, days + 1)
        return pages == 1 ? "1 front page" : "\(pages.formatted()) front pages"
    }

    // MARK: - Goal

    var goal: Int { model.goals.dailyGoal }

    var goalSinceText: String? {
        guard let last = model.goals.history.last else { return nil }
        return "Since \(last.date.formatted(.dateTime.month(.abbreviated).day()))"
    }

    // MARK: - Rest days

    struct Weekday: Identifiable, Hashable {
        let number: Int        // Calendar numbering: 1 = Sunday ... 7 = Saturday
        let letter: String
        let name: String
        var id: Int { number }
    }

    /// Display order, Sunday first.
    let weekdays: [Weekday] = [
        Weekday(number: 1, letter: "S", name: "Sunday"),
        Weekday(number: 2, letter: "M", name: "Monday"),
        Weekday(number: 3, letter: "T", name: "Tuesday"),
        Weekday(number: 4, letter: "W", name: "Wednesday"),
        Weekday(number: 5, letter: "T", name: "Thursday"),
        Weekday(number: 6, letter: "F", name: "Friday"),
        Weekday(number: 7, letter: "S", name: "Saturday")
    ]

    func isRestDay(_ weekday: Int) -> Bool {
        model.goals.restWeekdays.contains(weekday)
    }

    func toggleRestDay(_ weekday: Int) {
        var days = model.goals.restWeekdays
        if days.contains(weekday) { days.remove(weekday) } else { days.insert(weekday) }
        model.goals.setRestWeekdays(days)
    }

    var restCountText: String {
        let count = model.goals.restWeekdays.count
        switch count {
        case 0: return "None set"
        case 1: return "1 day a week"
        default: return "\(count) days a week"
        }
    }

    // MARK: - Goal history

    /// Newest change first, for the log.
    var historyNewestFirst: [GoalChangeRecord] { model.goals.history.reversed() }

    private var windowStart: Date { weeks.first?.start ?? Date() }

    /// Goal changes that fall inside the chart.
    var changesInChart: [GoalChangeRecord] {
        model.goals.history.filter { $0.date >= windowStart && $0.direction != .first }
    }

    /// Points for the goal's step line: start of the chart, each change, and today.
    var goalLine: [GoalPoint] {
        let history = model.goals.history
        let startGoal = history.last(where: { $0.date <= windowStart })?.newGoal
            ?? history.first?.newGoal
            ?? model.goals.dailyGoal
        var points = [GoalPoint(date: windowStart, goal: startGoal)]
        for change in history where change.date > windowStart {
            points.append(GoalPoint(date: change.date, goal: change.newGoal))
        }
        points.append(GoalPoint(date: Date(), goal: model.goals.dailyGoal))
        return points
    }

    /// Y-axis range that fits both lines, in whole thousands.
    var chartRange: ClosedRange<Int> {
        let values: [Int] = weeks.map(\.average) + goalLine.map(\.goal)
        let smallest: Int = values.min() ?? 5_000
        let largest: Int = values.max() ?? 10_000
        let low: Int = max(0, (smallest - 500) / 1_000 * 1_000)
        let high: Int = max(low + 1_000, (largest + 999) / 1_000 * 1_000)
        return low...high
    }

    func reason(for change: GoalChangeRecord) -> String {
        switch change.direction {
        case .first:
            return "Welcome to the paper."
        case .up, .down:
            guard let average = change.averageBefore else { return "" }
            return "You averaged \(average.formatted()) steps the 2 weeks before."
        }
    }

    var pipNote: String {
        let history = model.goals.history
        if let dip = history.lastIndex(where: { $0.direction == .down }),
           let rebound = history[(dip + 1)...].first(where: { $0.direction == .up }) {
            let daysBetween: Int = Calendar.current.dateComponents([.day], from: history[dip].date, to: rebound.date).day ?? 0
            let weeksLater: Int = max(1, daysBetween / 7)
            let unit = weeksLater == 1 ? "week" : "weeks"
            return "Lowering a goal isn't losing. You bounced back to \(rebound.newGoal.formatted()) \(weeksLater) \(unit) later."
        }
        if history.last?.direction == .down {
            return "Lowering a goal isn't losing. A goal you hit most days keeps the paper printing."
        }
        return "Every change is logged here, with the steps behind it."
    }
}
