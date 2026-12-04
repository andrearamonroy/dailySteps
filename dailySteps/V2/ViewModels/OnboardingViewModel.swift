//
//  OnboardingViewModel.swift
//  dailySteps v2
//
//  New users: Intro 1 (name) and Intro 2 (goal, 7 AM paper).
//  Updating v1 users: the one-page "Extra! Extra!" welcome instead.
//

import Foundation
import Observation
import UserNotifications

@Observable
@MainActor
final class OnboardingViewModel {
    enum Step { case name, goal }

    struct Preset: Identifiable, Hashable {
        let steps: Int
        let name: String
        var id: Int { steps }
    }

    static let presets: [Preset] = [
        Preset(steps: 5_000, name: "Morning Edition, easy"),
        Preset(steps: 6_000, name: "Daily Edition, steady"),
        Preset(steps: 8_000, name: "Sunday Edition, classic"),
        Preset(steps: 10_000, name: "Special Edition, big")
    ]

    private let model: AppModel
    private let notifications: PaperNotifications

    var step: Step = .name
    var name: String
    var goal: Int
    private(set) var isHired = false
    private(set) var notificationStatus: UNAuthorizationStatus = .notDetermined
    private(set) var backIssueCount = 0

    init(model: AppModel, notifications: PaperNotifications = .shared) {
        self.model = model
        self.notifications = notifications
        self.name = model.profile.name
        self.goal = 6_000
    }

    func load() async {
        notificationStatus = await notifications.authorizationStatus()
        let days = await model.steps.recentDays(count: 90)
        backIssueCount = days.dropLast().filter { $0.steps > 0 }.count
    }

    // MARK: - Intro 1: name

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    var canContinueFromName: Bool { !trimmedName.isEmpty }
    var bylineName: String { trimmedName.isEmpty ? "Your Name" : trimmedName }
    var previewHeadline: String { "Local Walker \(bylineName) Joins the Paper; Pip Thrilled" }

    func goToGoal() {
        guard canContinueFromName else { return }
        step = .goal
    }

    func backToName() { step = .name }

    // MARK: - Intro 2: goal

    func decrease() { goal = max(1_000, goal - 500) }
    func increase() { goal = min(30_000, goal + 500) }
    func choose(_ preset: Preset) { goal = preset.steps }

    var columnsText: String {
        let columns: Int = Int((Double(goal) / 1_000).rounded(.up))
        return "\(columns) columns of type to fill each day"
    }

    /// Saves the name and goal: the new reporter is hired.
    func startThePresses() {
        model.profile.setName(trimmedName)
        model.goals.setGoal(goal, averageBefore: nil)
        isHired = true
    }

    // MARK: - The 7 AM paper

    var wantsMorningPaperQuestion: Bool { notificationStatus == .notDetermined }
    var morningPaperIsOn: Bool { notificationStatus == .authorized || notificationStatus == .provisional }

    func askForMorningPaper() async {
        await notifications.requestPermission()
        notificationStatus = await notifications.authorizationStatus()
    }

    // MARK: - Finish

    /// New users: done with the intro. They never see the update welcome.
    func finishIntro() {
        model.profile.completeOnboarding()
        model.profile.markWhatsNewSeen(version: V2Switch.whatsNewVersion)
    }

    /// Updating users: done with the update welcome.
    func finishWhatsNew() {
        model.profile.markWhatsNewSeen(version: V2Switch.whatsNewVersion)
    }

    // MARK: - Update welcome text

    var welcomeBackLine: String {
        let name = trimmedName.isEmpty ? "reporter" : trimmedName
        let goal = model.goals.dailyGoal.formatted()
        if backIssueCount > 0 {
            return "Welcome back, \(name). Your \(goal) step goal came with you, and we printed \(backIssueCount) back issues from your step history."
        }
        return "Welcome back, \(name). Your \(goal) step goal came with you."
    }
}
