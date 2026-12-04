//
//  dailyStepsApp.swift
//  dailySteps
//
//  Created by Andrea on 4/20/25.
//

import SwiftUI
import BackgroundTasks
import WidgetKit

@main
struct dailyStepsApp: App {

    init(){
        BGTaskScheduler.shared.register(
               forTaskWithIdentifier: "com.andrearamonroy.dailySteps.refresh",
               using: nil
           ) { task in
               guard let refreshTask = task as? BGAppRefreshTask else { return }
               
               // Reschedule for next midnight
               Self.scheduleNextMidnightRefresh()
               
               // Reload widget
               WidgetCenter.shared.reloadAllTimelines()
               
               refreshTask.setTaskCompleted(success: true)
           }
           
           Self.scheduleNextMidnightRefresh()

        // v2: create the real data hooks at launch, so HealthKit's background updates
        // are running even when iOS wakes the app without opening a window.
        if V2Switch.isOn {
            _ = AppModel.live
        }
    }
    
    var body: some Scene {
        WindowGroup {
            if V2Switch.isOn {  // see V2/App/V2Switch.swift
                V2RootView(model: .live)
            } else {
                V1RootView()
            }
        }
    }
    
    static func scheduleNextMidnightRefresh() {
        let request = BGAppRefreshTaskRequest(identifier: "com.andrearamonroy.dailySteps.refresh")
        let midnight = Calendar.current.startOfDay(for: Date().addingTimeInterval(86400))
        request.earliestBeginDate = midnight
        try? BGTaskScheduler.shared.submit(request)
    }
}

/// The v1 app, unchanged. Lives in its own view so v2 never creates v1's
/// MainViewModel (which would start a second step tracker). Deleted with v1.
struct V1RootView: View {
    let persistenceController = PersistenceController.shared
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var mainViewModel = MainViewModel()
    @State private var hasCompletedOnboarding = UserDefaults.standard.bool(forKey: "hasCompletedOnboarding")
    @StateObject private var appState = AppState()
    @State private var isShowingSplash = true

    var body: some View {
        ZStack {
            ZStack {
                if hasCompletedOnboarding {
                    HomeView()
                        .environmentObject(mainViewModel)
                        .environment(\.managedObjectContext, persistenceController.container.viewContext)
                        .environmentObject(appState)
                        .onAppear {
                            mainViewModel.appState = appState
                        }
                } else {
                    WelcomeView(hasCompletedOnboarding: $hasCompletedOnboarding)
                }
            }

            // Splash on top
            if isShowingSplash {
                LetteringView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(.systemBackground).ignoresSafeArea())
                    .ignoresSafeArea()
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                withAnimation(.easeInOut(duration: 0.4)) {
                    isShowingSplash = false
                }
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            // any time the app goes to the background the steps will be saved
            if newPhase == .background {
                mainViewModel.healthManager.saveStepsForToday(stepCount: mainViewModel.healthManager.stepCount, context: persistenceController.container.viewContext)
            }
        }
    }
}
