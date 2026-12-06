//
//  ArchiveViewModel.swift
//  dailySteps v2
//
//  The Archive tab: this week's review and a month of back issues.
//  Every past day can be reopened as its own front page.
//

import Foundation
import Observation

@Observable
@MainActor
final class ArchiveViewModel {
    enum Mode: String, CaseIterable, Identifiable {
        case week = "This Week"
        case month = "By Month"
        var id: String { rawValue }
    }

    struct WeekBar: Identifiable, Hashable {
        let date: Date
        let label: String
        let steps: Int
        let isBest: Bool
        let metGoal: Bool
        /// False for days before your first day on file.
        let isOnFile: Bool
        var id: Date { date }
    }

    enum CellLevel { case empty, low, middle, goal }

    struct MonthCell: Identifiable, Hashable {
        let id: Int
        let dayNumber: Int?
        let summary: DaySummary?
        let level: CellLevel
        let isBest: Bool
    }

    struct TopStory: Identifiable, Hashable {
        let summary: DaySummary
        let headline: String
        var id: Date { summary.date }
    }

    var mode: Mode = .week
    private(set) var monthStart: Date
    private(set) var days: [DaySummary] = []
    private(set) var isLoading = true

    private let model: AppModel
    private let engine: EditionEngine
    @ObservationIgnored private var editionCache: [Date: Edition] = [:]

    init(model: AppModel, engine: EditionEngine = .shared) {
        self.model = model
        self.engine = engine
        self.monthStart = Calendar.current.dateInterval(of: .month, for: Date())?.start ?? Date()
    }

    /// About four months of days: enough for the month view and week comparisons.
    func load() async {
        days = await model.steps.recentDays(count: 120)
        editionCache.removeAll()
        isLoading = false
    }

    var goal: Int { model.goals.dailyGoal }

    /// Every day before today.
    private var completed: [DaySummary] { Array(days.dropLast()) }

    /// The first day the Archive counts: the day you joined, or your first day with steps
    /// in Apple Health if that's earlier (those become back issues). Days before it aren't papers.
    private var archiveStart: Date {
        let joined = Calendar.current.startOfDay(for: model.profile.joinedDate)
        guard let firstWalk = days.first(where: { $0.steps > 0 })?.date else { return joined }
        return min(firstWalk, joined)
    }

    /// Finished days from the first day on file.
    private var onFile: [DaySummary] {
        let start = archiveStart
        return completed.filter { $0.date >= start }
    }

    private func isOnFile(_ date: Date) -> Bool { date >= archiveStart }

    // MARK: - Past front pages

    /// The front page that was printed about `day` (it ran the morning after).
    func edition(for day: DaySummary) -> Edition? {
        if let cached = editionCache[day.date] { return cached }
        guard let index = days.firstIndex(where: { $0.date == day.date }), index + 1 < days.count else { return nil }
        var edition = engine.makeEdition(
            days: Array(days[...(index + 1)]),
            goal: goal,
            restWeekdays: model.goals.restWeekdays,
            joinedDate: model.profile.joinedDate,
            today: days[index + 1].date
        )
        // The comic and gossip that ran that morning, if you wrote them.
        edition?.apply(EditorsDeskService.shared.cached(for: days[index + 1].date))
        editionCache[day.date] = edition
        return edition
    }

    // MARK: - This Week

    /// The last seven finished days (for the chart's dates), and the ones on file (for the numbers).
    private var lastSevenDays: [DaySummary] { Array(completed.suffix(7)) }
    private var thisWeek: [DaySummary] { lastSevenDays.filter { isOnFile($0.date) } }
    private var previousWeek: [DaySummary] { Array(completed.dropLast(7).suffix(7)).filter { isOnFile($0.date) } }

    var weekTotal: Int { thisWeek.map(\.steps).reduce(0, +) }

    /// False until at least one day this week has steps: the Archive shows its empty state.
    var hasWeekHistory: Bool { thisWeek.contains { $0.steps > 0 } }
    private var previousWeekTotal: Int { previousWeek.map(\.steps).reduce(0, +) }

    var weekRangeText: String {
        guard let first = lastSevenDays.first?.date, let last = lastSevenDays.last?.date else { return "" }
        let format = Date.FormatStyle.dateTime.month(.abbreviated).day()
        return "\(first.formatted(format)) \u{2013} \(last.formatted(format))"
    }

    var weekBars: [WeekBar] {
        let best = thisWeek.map(\.steps).max() ?? 0
        return lastSevenDays.map { day in
            let counted = isOnFile(day.date)
            return WeekBar(date: day.date,
                           label: day.date.formatted(.dateTime.weekday(.abbreviated)),
                           steps: counted ? day.steps : 0,
                           isBest: counted && day.steps == best && best > 0,
                           metGoal: counted && day.steps >= goal,
                           isOnFile: counted)
        }
    }

    var weekAverage: Int { thisWeek.isEmpty ? 0 : weekTotal / thisWeek.count }

    var goalsHitText: String {
        let hits = thisWeek.filter { $0.steps >= goal }.count
        return "\(hits) of \(thisWeek.count)"
    }

    var versusLastWeekText: String {
        guard previousWeekTotal > 0 else { return "New" }
        let change = Double(weekTotal - previousWeekTotal) / Double(previousWeekTotal)
        let percent = Int((change * 100).rounded())
        return percent >= 0 ? "+\(percent)%" : "\(percent)%"
    }

    var weekHeadline: String {
        let total = weekTotal.formatted()
        guard previousWeekTotal > 0 else { return "Walker Logs \(total) Steps in First Week on the Job" }
        if weekTotal >= previousWeekTotal {
            return isBestWeekInArchive ? "Walker Logs \(total) Steps, Best Week in the Archive" : "Walker Logs \(total) Steps, Topping Last Week"
        }
        return "A Quieter Week: \(total) Steps, and Pip Is Unbothered"
    }

    var weekDeck: String {
        guard let best = thisWeek.max(by: { $0.steps < $1.steps }), best.steps > 0 else {
            return "The week is still being written"
        }
        return "\(best.date.formatted(.dateTime.weekday(.wide))) named player of the week with \(best.steps.formatted()) steps"
    }

    private var isBestWeekInArchive: Bool {
        // Compare with every earlier 7-day block in the archive.
        var blocks: [Int] = []
        var remaining = onFile.dropLast(7)
        while remaining.count >= 7 {
            blocks.append(remaining.suffix(7).map(\.steps).reduce(0, +))
            remaining = remaining.dropLast(7)
        }
        return weekTotal >= (blocks.max() ?? 0)
    }

    /// Pip's tip: the weekday with the lowest average over the archive.
    var forecast: String {
        let calendar = Calendar.current
        var totals: [Int: (sum: Int, count: Int)] = [:]
        for day in completed where day.steps > 0 {
            let weekday = calendar.component(.weekday, from: day.date)
            let current = totals[weekday] ?? (0, 0)
            totals[weekday] = (current.sum + day.steps, current.count + 1)
        }
        let restDays = model.goals.restWeekdays
        let averages = totals
            .filter { !restDays.contains($0.key) && $0.value.count >= 2 }
            .map { (weekday: $0.key, average: $0.value.sum / $0.value.count) }
        guard let slowest = averages.min(by: { $0.average < $1.average }) else {
            return "Keep walking and Pip will spot your patterns."
        }
        let name = calendar.weekdaySymbols[slowest.weekday - 1]
        return "\(name)s are your slowest day. A short lunch walk would make next week a record."
    }

    // MARK: - By Month

    var monthTitle: String {
        monthStart.formatted(.dateTime.month(.wide).year())
    }

    var canGoToPreviousMonth: Bool {
        guard let first = onFile.first?.date else { return false }
        return first < monthStart
    }

    var canGoToNextMonth: Bool {
        let current = Calendar.current.dateInterval(of: .month, for: Date())?.start ?? Date()
        return monthStart < current
    }

    func previousMonth() { moveMonth(by: -1) }
    func nextMonth() { moveMonth(by: 1) }

    private func moveMonth(by value: Int) {
        if let moved = Calendar.current.date(byAdding: .month, value: value, to: monthStart) {
            monthStart = moved
        }
    }

    private var monthDays: [DaySummary] {
        let calendar = Calendar.current
        return onFile.filter { calendar.isDate($0.date, equalTo: monthStart, toGranularity: .month) }
    }

    /// Weekday letters in the user's calendar order (Sunday or Monday first).
    var weekdayLetters: [String] {
        let calendar = Calendar.current
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let first = calendar.firstWeekday - 1
        return Array(symbols[first...] + symbols[..<first])
    }

    var monthCells: [MonthCell] {
        let calendar = Calendar.current
        guard let range = calendar.range(of: .day, in: .month, for: monthStart) else { return [] }
        let firstWeekday = calendar.component(.weekday, from: monthStart)
        let leadingBlanks = (firstWeekday - calendar.firstWeekday + 7) % 7
        let byDay = Dictionary(uniqueKeysWithValues: monthDays.map { (calendar.component(.day, from: $0.date), $0) })
        let best = monthDays.map(\.steps).max() ?? 0

        var cells: [MonthCell] = (0..<leadingBlanks).map {
            MonthCell(id: -1 - $0, dayNumber: nil, summary: nil, level: .empty, isBest: false)
        }
        for dayNumber in range {
            let summary = byDay[dayNumber]
            cells.append(MonthCell(id: dayNumber,
                                   dayNumber: dayNumber,
                                   summary: summary,
                                   level: level(for: summary),
                                   isBest: summary != nil && summary?.steps == best && best > 0))
        }
        return cells
    }

    private func level(for summary: DaySummary?) -> CellLevel {
        guard let steps = summary?.steps, steps > 0 else { return .empty }
        if steps >= goal { return .goal }
        return steps >= 5_000 ? .middle : .low
    }

    var monthTotalText: String {
        let total = monthDays.map(\.steps).reduce(0, +)
        return total >= 1_000 ? "\(Int((Double(total) / 1_000).rounded()))k" : total.formatted()
    }

    var monthAverageText: String {
        let walked = monthDays.filter { $0.steps > 0 }
        guard !walked.isEmpty else { return "0" }
        return (walked.map(\.steps).reduce(0, +) / walked.count).formatted()
    }

    var monthGoalsText: String {
        "\(monthDays.filter { $0.steps >= goal }.count) / \(monthDays.count)"
    }

    var monthHeadline: String {
        let total = monthDays.map(\.steps).reduce(0, +)
        guard total > 0 else {
            return "The \(monthStart.formatted(.dateTime.month(.wide))) Archive Awaits Its First Edition"
        }
        let miles = Int((Double(total) * DaySignals.milesPerStep).rounded())
        let month = monthStart.formatted(.dateTime.month(.wide))
        return "Walker Covers \(miles) Miles in \(month)"
    }

    /// False until at least one day this month has steps: the month shows its empty state.
    var hasMonthHistory: Bool { monthDays.contains { $0.steps > 0 } }

    var monthEmptyMessage: String {
        let isThisMonth = Calendar.current.isDate(monthStart, equalTo: Date(), toGranularity: .month)
        return isThisMonth
            ? "No back issues on file yet. Every day you walk prints a front page, and it lands here the next morning. Tap any day to reread it."
            : "No back issues on file for \(monthStart.formatted(.dateTime.month(.wide))). Pip checked twice."
    }

    var topStories: [TopStory] {
        monthDays
            .filter { $0.steps > 0 }
            .sorted { $0.steps > $1.steps }
            .prefix(3)
            .map { TopStory(summary: $0, headline: edition(for: $0)?.headline ?? "\($0.steps.formatted()) Steps") }
    }

    var collectorText: String {
        let count = monthDays.filter { $0.steps > 0 }.count
        return count == 1 ? "1 front page" : "\(count) front pages"
    }
}
