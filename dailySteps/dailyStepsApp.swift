//
//  dailyStepsApp.swift
//  dailySteps
//
//  Created by Andrea on 4/20/25.
//  v2: The Daily Steps as a newspaper. The app's screens live in V2/.
//

import SwiftUI
import BackgroundTasks
import WidgetKit

@main
struct dailyStepsApp: App {

    init() {
        BGTaskScheduler.shared.register(
            forTaskWithIdentifier: "com.andrearamonroy.dailySteps.refresh",
            using: nil
        ) { task in
            guard let refreshTask = task as? BGAppRefreshTask else { return }
            // Reschedule for next midnight, then give the widgets the new day.
            Self.scheduleNextMidnightRefresh()
            WidgetCenter.shared.reloadAllTimelines()
            refreshTask.setTaskCompleted(success: true)
        }
        Self.scheduleNextMidnightRefresh()

        // Create the real data hooks at launch, so HealthKit's background updates
        // are running even when iOS wakes the app without opening a window.
        _ = AppModel.live
    }

    var body: some Scene {
        WindowGroup {
            V2RootView(model: .live)
        }
    }

    static func scheduleNextMidnightRefresh() {
        let request = BGAppRefreshTaskRequest(identifier: "com.andrearamonroy.dailySteps.refresh")
        let midnight = Calendar.current.startOfDay(for: Date().addingTimeInterval(86400))
        request.earliestBeginDate = midnight
        try? BGTaskScheduler.shared.submit(request)
    }
}
