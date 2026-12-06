//
//  FrontPageViewModel.swift
//  dailySteps v2
//
//  Everything the Front Page shows, worked out from the data sources.
//  Views only read from here; they never touch HealthKit or storage.
//

import Foundation
import Observation

@Observable
@MainActor
final class FrontPageViewModel {
    private let model: AppModel
    private let engine: EditionEngine

    private(set) var edition: Edition?
    private(set) var isLoading = true

    init(model: AppModel, engine: EditionEngine = .shared) {
        self.model = model
        self.engine = engine
    }

    /// Loads the last 30 days and writes today's paper. Call when the screen appears
    /// and again when the app comes back to the foreground on a new day.
    func load() async {
        let days = await model.steps.recentDays(count: 30)
        var made = engine.makeEdition(
            days: days,
            goal: model.goals.dailyGoal,
            restWeekdays: model.goals.restWeekdays,
            joinedDate: model.profile.joinedDate
        )
        // Show the saved copy of today's desk right away, then check the Newsroom.
        desk = EditorsDeskService.shared.cached(for: Date())
        made?.apply(desk)
        edition = made
        isLoading = false
        publishWidgetSnapshot()

        if let fresh = await EditorsDeskService.shared.desk(for: Date()) {
            desk = fresh
            edition?.apply(fresh)
            publishWidgetSnapshot()
        }
    }

    /// Today's comic and gossip from the Newsroom.
    private(set) var desk: EditorsDesk?

    /// For readers with no step history yet: a paper with only the Newsroom's comic and
    /// gossip, so even brand-new users get today's Funnies and Gossip Column.
    var newsroomOnlyEdition: Edition? {
        guard edition == nil, let desk else { return nil }
        var paper = Edition(storyDate: Date(), issueNumber: 1, headline: "", deck: "", story: [],
                            gossip: GossipItem(headline: "", tagline: "", body: ""), comic: [],
                            steps: 0, miles: 0, streak: 0, thisWeekSteps: 0, lastWeekSteps: 0,
                            templateIDs: [])
        paper.apply(desk)
        return paper
    }

    /// Hands today's paper to the widgets. Called after loading and as steps come in.
    func publishWidgetSnapshot() {
        WidgetSnapshotWriter.write(PaperWidgetSnapshot(
            day: RumorMillStore.key(for: Date()),
            goal: goal,
            todaySteps: todaySteps,
            earlyProof: earlyProof,
            headline: edition?.headline ?? "",
            gossipHeadline: (edition ?? newsroomOnlyEdition)?.gossip.headline ?? "",
            streak: edition?.streak ?? 0,
            issueNumber: edition?.issueNumber ?? 1
        ))
    }

    // MARK: - Masthead

    var datelineDate: String {
        Date().formatted(.dateTime.weekday(.wide).month(.abbreviated).day())
    }

    var issueLabel: String {
        "Issue No. \(edition?.issueNumber ?? 1)"
    }

    var streakLabel: String {
        "Streak \(edition?.streak ?? 0)"
    }

    // MARK: - Today's Edition (live)

    var todaySteps: Int { model.steps.todaySteps }
    var goal: Int { model.goals.dailyGoal }
    var isRestDayToday: Bool {
        model.goals.restWeekdays.contains(Calendar.current.component(.weekday, from: Date()))
    }

    var columnsTotal: Int { max(1, Int((Double(goal) / 1_000).rounded(.up))) }
    var columnsSet: Int { min(columnsTotal, todaySteps / 1_000) }

    /// The comic for tomorrow's paper goes to print halfway to the goal.
    var comicUnlockColumn: Int { max(1, columnsTotal / 2) }

    var stepsLeft: Int { max(0, goal - todaySteps) }

    /// Roughly 100 steps a minute at a normal walking pace.
    var minutesLeft: Int { Int((Double(stepsLeft) / 100).rounded(.up)) }

    var goalReachedToday: Bool { todaySteps >= goal }

    var printingNote: String {
        if goalReachedToday {
            return "All \(columnsTotal) columns are set. Tomorrow's front page is going to print."
        }
        let comic = columnsSet >= comicUnlockColumn
            ? "The comic is already at the printer."
            : "The comic goes to print at column \(comicUnlockColumn)."
        return "Each column is 1,000 steps. \(columnsSet) of \(columnsTotal) set in type. \(comic) About \(minutesLeft) minutes of walking to finish."
    }

    var earlyProof: String {
        engine.earlyProof(steps: todaySteps, goal: goal, isRestDay: isRestDayToday)
    }

    // MARK: - Yesterday

    var storyKicker: String {
        guard let date = edition?.storyDate else { return "Yesterday's Front Page" }
        return "\(date.formatted(.dateTime.weekday(.wide)))'s Front Page"
    }

    var milesText: String {
        (edition?.miles ?? 0).formatted(.number.precision(.fractionLength(1)))
    }

    // MARK: - Sports

    var sportsHeadline: String {
        guard let edition else { return "" }
        let this = Self.shortThousands(edition.thisWeekSteps)
        let last = Self.shortThousands(edition.lastWeekSteps)
        if edition.lastWeekSteps == 0 { return "Season Opener: \(this) Steps This Week" }
        return edition.thisWeekSteps >= edition.lastWeekSteps
            ? "You Top Last Week, \(this)–\(last)"
            : "Last Week Edges You, \(last)–\(this)"
    }

    var sportsNote: String {
        guard let edition, edition.lastWeekSteps > 0 else { return "The first week is always the hardest to beat." }
        let difference = abs(edition.thisWeekSteps - edition.lastWeekSteps)
        return edition.thisWeekSteps >= edition.lastWeekSteps
            ? "A \(difference.formatted())-step win over the past 7 days."
            : "\(difference.formatted()) steps to make up this week."
    }

    var streakHeadline: String {
        let streak = edition?.streak ?? 0
        switch streak {
        case 0: return "Streak Starts Fresh Today"
        case 1: return "Day One of a New Streak"
        default: return "\(streak) Days and Counting"
        }
    }

    var streakNote: String {
        model.goals.restWeekdays.isEmpty
            ? "Every day at goal adds a day."
            : "Rest days keep the streak safe."
    }

    private static func shortThousands(_ value: Int) -> String {
        value >= 1_000 ? "\(Int((Double(value) / 1_000).rounded()))k" : value.formatted()
    }
}
