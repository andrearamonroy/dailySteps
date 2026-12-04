//
//  PaperNotifications.swift
//  dailySteps v2
//
//  v2's notifications, replacing v1's ten a day:
//   • "Your paper has arrived" at 7 AM, scheduled a week ahead.
//     Today's carries the real headline when the app runs before 7 AM.
//   • At most one evening nudge (7:30 PM), only when you're within reach of your goal.
//
//  Call `refresh(...)` when the app comes to the foreground, and from the step hook
//  whenever today's steps change, so the evening nudge appears or disappears in time.
//

import Foundation
import UserNotifications

@MainActor
final class PaperNotifications {
    static let shared = PaperNotifications()

    private let center = UNUserNotificationCenter.current()
    private let morningHour = 7
    private let eveningHour = 19
    private let eveningMinute = 30
    private let daysAhead = 7
    private let nudgeID = "v2.eveningNudge"

    /// Everything v1 scheduled. Removed once, the first time v2 runs.
    private let legacyIDs: [String] = ["dailyGoalReminder", "encouragingMessage", "eveningReminder"]
        + (0..<10).map { "encouragement-\($0)" }

    // MARK: - Permission

    func authorizationStatus() async -> UNAuthorizationStatus {
        await center.notificationSettings().authorizationStatus
    }

    /// Asks once. Returns true if notifications are allowed.
    @discardableResult
    func requestPermission() async -> Bool {
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        return granted
    }

    // MARK: - Scheduling

    func removeLegacyNotifications() {
        center.removePendingNotificationRequests(withIdentifiers: legacyIDs)
    }

    /// Re-plans the week's morning papers and today's evening nudge.
    /// - Parameters:
    ///   - todayHeadline: the headline of today's paper, if it's known.
    func refresh(todayHeadline: String?, todaySteps: Int, goal: Int, isRestDay: Bool) async {
        removeLegacyNotifications()
        guard await authorizationStatus() == .authorized else { return }
        await scheduleMorningPapers(todayHeadline: todayHeadline)
        await updateEveningNudge(todaySteps: todaySteps, goal: goal, isRestDay: isRestDay)
    }

    private func scheduleMorningPapers(todayHeadline: String?) async {
        let calendar = Calendar.current
        let now = Date()
        let today = calendar.startOfDay(for: now)

        // Clear the papers we planned before, then plan the next week again.
        let pending = await center.pendingNotificationRequests()
        let oldPapers = pending.map(\.identifier).filter { $0.hasPrefix("v2.paper.") }
        center.removePendingNotificationRequests(withIdentifiers: oldPapers)

        for offset in 0..<daysAhead {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                  let deliverAt = calendar.date(bySettingHour: morningHour, minute: 0, second: 0, of: day),
                  deliverAt > now else { continue }

            let content = UNMutableNotificationContent()
            content.title = "Your paper has arrived \u{1F5DE}\u{FE0F}"
            if offset == 0, let todayHeadline {
                content.body = "Today's headline: \(todayHeadline)"
            } else {
                let yesterday = calendar.date(byAdding: .day, value: -1, to: day) ?? day
                content.body = "Pip has finished writing about your \(yesterday.formatted(.dateTime.weekday(.wide))). Come read the headline."
            }
            content.sound = .default

            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: deliverAt)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            let id = "v2.paper.\(RumorMillStore.key(for: day))"
            try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        }
    }

    /// Schedules tonight's nudge only when it would help: not a rest day, goal not met,
    /// and at least 60% of the way there. Otherwise removes it.
    func updateEveningNudge(todaySteps: Int, goal: Int, isRestDay: Bool) async {
        center.removePendingNotificationRequests(withIdentifiers: [nudgeID])
        guard await authorizationStatus() == .authorized else { return }

        let calendar = Calendar.current
        let now = Date()
        guard let deliverAt = calendar.date(bySettingHour: eveningHour, minute: eveningMinute, second: 0, of: now),
              deliverAt > now,
              !isRestDay,
              goal > 0,
              todaySteps < goal,
              Double(todaySteps) >= Double(goal) * 0.6 else { return }

        let left = goal - todaySteps
        let content = UNMutableNotificationContent()
        content.title = "Stop the presses!"
        content.body = "Just \(left.formatted()) steps from tomorrow's front page. A short walk would do it."
        content.sound = .default

        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: deliverAt)
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        try? await center.add(UNNotificationRequest(identifier: nudgeID, content: content, trigger: trigger))
    }
}
