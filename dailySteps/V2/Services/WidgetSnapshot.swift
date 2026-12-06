//
//  WidgetSnapshot.swift
//  dailySteps v2
//
//  What the widgets need from today's paper, saved to the App Group for the widget extension.
//  The widget extension has its own copy of PaperWidgetSnapshot (dailyStepsWidget/PaperWidgets.swift).
//  Keep the two in sync: same fields, same names.
//
//  Live step counts don't come from here. The widgets read "currentStepCount", which
//  HealthManager keeps up to date, so they stay current even when the app is closed.
//

import Foundation
import WidgetKit

struct PaperWidgetSnapshot: Codable, Equatable {
    /// The day this snapshot belongs to, "2026-12-05".
    var day: String
    var goal: Int
    var todaySteps: Int
    /// Today's live headline ("Saturday Picks Up Speed, Pip Hopeful").
    var earlyProof: String
    /// Today's printed front-page headline (about yesterday).
    var headline: String
    var gossipHeadline: String
    var streak: Int
    var issueNumber: Int
}

@MainActor
enum WidgetSnapshotWriter {
    static let storageKey = "v2.widget.snapshot"
    static let widgetKinds = ["dailyStepsWidget", "v2.paper.gossip"]

    private static let defaults = UserDefaults(suiteName: "group.com.andrearamonroy.dailySteps")
    private static var lastWritten: PaperWidgetSnapshot?
    private static var lastReload: Date = .distantPast

    /// Saves the snapshot and asks the widgets to redraw: right away when the headlines
    /// change, otherwise at most once a minute.
    static func write(_ snapshot: PaperWidgetSnapshot) {
        guard snapshot != lastWritten else { return }
        let headlinesChanged = lastWritten?.day != snapshot.day
            || lastWritten?.headline != snapshot.headline
            || lastWritten?.gossipHeadline != snapshot.gossipHeadline
            || lastWritten?.goal != snapshot.goal
        lastWritten = snapshot

        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults?.set(data, forKey: storageKey)

        if headlinesChanged || Date().timeIntervalSince(lastReload) > 60 {
            lastReload = Date()
            for kind in widgetKinds {
                WidgetCenter.shared.reloadTimelines(ofKind: kind)
            }
        }
    }
}

extension WidgetSnapshotWriter {
    /// Builds today's snapshot straight from the data, without needing the Front Page open.
    /// Called when the app launches and each time it comes back to the foreground.
    static func publish(from model: AppModel) async {
        let days = await model.steps.recentDays(count: 30)
        let goals = model.goals
        let goal = goals.dailyGoal
        let steps = model.steps.todaySteps
        let weekday = Calendar.current.component(.weekday, from: Date())
        let engine = EditionEngine.shared
        var edition = engine.makeEdition(
            days: days,
            goal: goal,
            restWeekdays: goals.restWeekdays,
            joinedDate: model.profile.joinedDate
        )
        let desk = await EditorsDeskService.shared.desk(for: Date())
        edition?.apply(desk)
        // New readers have no edition yet, but still get the Newsroom's gossip on the widget.
        let deskGossip: String = (desk?.hasGossip ?? false) ? (desk?.gossipHeadline ?? "") : ""
        write(PaperWidgetSnapshot(
            day: RumorMillStore.key(for: Date()),
            goal: goal,
            todaySteps: steps,
            earlyProof: engine.earlyProof(steps: steps, goal: goal, isRestDay: goals.restWeekdays.contains(weekday)),
            headline: edition?.headline ?? "",
            gossipHeadline: edition?.gossip.headline ?? deskGossip,
            streak: edition?.streak ?? 0,
            issueNumber: edition?.issueNumber ?? 1
        ))
    }
}
