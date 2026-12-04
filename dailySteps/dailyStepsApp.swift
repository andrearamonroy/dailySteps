//
//  dailyStepsApp.swift
//  dailySteps
//
//  Created by Andrea on 4/20/25.
//

import SwiftUI
import BackgroundTasks
import WidgetKit

/// v2 switch. Debug builds (running from Xcode) open the new newspaper app;
/// release builds keep shipping v1 until v2 is finished. Set to false to see v1 again.
#if DEBUG
private let showV2 = true
#else
private let showV2 = false
#endif

@main
struct dailyStepsApp: App {
    let persistenceController = PersistenceController.shared
    
    //might use later to know what scene or state the app is in 
    @Environment(\.scenePhase) private var scenePhase
  

    @StateObject private var mainViewModel = MainViewModel()
    
    @State private var hasCompletedOnboarding = UserDefaults.standard.bool(forKey: "hasCompletedOnboarding")
    
    @StateObject private var appState = AppState()
    
    @State private var isShowingSplash = true
   
    init(){
#if DEBUG
       // setupCloudKitmain()
#endif
        
        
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
    }
    
  
    
    var body: some Scene {
        
        WindowGroup {
            if showV2 {
                V2RootView()
            } else {
                ZStack {
                    // Your existing code — unchanged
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
                            .zIndex(1) // ensures it always sits on top
                    }
                }
                .onAppear {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                        withAnimation(.easeInOut(duration: 0.4)) {
                            isShowingSplash = false
                        }
                    }
                }
            }
        }
        .onChange(of: scenePhase) {  oldPhase, newPhase in
            //any time the app goes to the background the steps will be saved
            if newPhase == .background {
                mainViewModel.healthManager.saveStepsForToday(stepCount: mainViewModel.healthManager.stepCount, context: persistenceController.container.viewContext)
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
