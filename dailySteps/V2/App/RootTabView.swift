//
//  RootTabView.swift
//  dailySteps v2
//
//  The v2 app shell: the paper drops in, then three sections behind a newspaper-style tab bar.
//  Each tab shows its real screen as it is built; the rest show placeholders.
//

import SwiftUI

/// The app's root view, used by dailyStepsApp.
/// Decides what to show: the intro for new users, the "Extra! Extra!" welcome once for
/// people updating from v1, then the paper itself.
struct V2RootView: View {
    @State private var model: AppModel
    @Environment(\.scenePhase) private var scenePhase

    init(model: AppModel = .preview()) {
        FontRegistrar.registerAll()
        _model = State(initialValue: model)
    }

    var body: some View {
        Group {
            if !model.profile.hasCompletedOnboarding {
                OnboardingFlow()
            } else if model.profile.lastSeenWhatsNewVersion != WhatsNew.version {
                WhatsNewView()
            } else {
                RootTabView()
                    // Now that the welcome pages are done, ask for Health access.
                    .task { model.steps.startUpdates() }
            }
        }
        .environment(model)
        .animation(.easeInOut(duration: 0.4), value: model.profile.hasCompletedOnboarding)
        .animation(.easeInOut(duration: 0.4), value: model.profile.lastSeenWhatsNewVersion)
        // Widgets get today's paper on every launch, whichever screen opens first.
        .task { await WidgetSnapshotWriter.publish(from: model) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await WidgetSnapshotWriter.publish(from: model) }
            }
        }
    }
}

enum PaperTab: String, CaseIterable, Identifiable {
    case frontPage, archive, me   // Workouts tab removed for v2.0; add `workouts` back here to restore it
    var id: String { rawValue }

    var title: String {
        switch self {
        case .frontPage: return "Front Page"
        case .archive: return "Archive"
        case .me: return "Me"
        }
    }

    var symbol: String {
        switch self {
        case .frontPage: return "newspaper"
        case .archive: return "archivebox"
        case .me: return "person.text.rectangle"
        }
    }
}

struct RootTabView: View {
    @State private var selection: PaperTab = .frontPage
    @State private var hasLanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                switch selection {
                case .frontPage:
                    FrontPageScreen()
                case .archive:
                    ArchiveScreen()
                case .me:
                    MeScreen()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .id(selection)
            .transition(.opacity)

            PaperTabBar(selection: $selection)
        }
        .paperBackground()
        // The paper lands on the doorstep: drops in and unfolds from the top edge.
        .rotation3DEffect(.degrees(hasLanded ? 0 : 40), axis: (x: 1, y: 0, z: 0), anchor: .top, perspective: 0.6)
        .offset(y: hasLanded ? 0 : -40)
        .opacity(hasLanded ? 1 : 0)
        .onAppear {
            guard !hasLanded else { return }
            if reduceMotion {
                hasLanded = true
            } else {
                withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.8)) { hasLanded = true }
                SoundService.shared.play(.rustle)
            }
        }
        .task { await refreshNotifications() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await refreshNotifications() }
            }
        }
    }

    /// Re-plans the 7 AM papers (with today's real headline) and tonight's nudge.
    private func refreshNotifications() async {
        let days = await model.steps.recentDays(count: 30)
        let goals = model.goals
        let headline = EditionEngine.shared.makeEdition(
            days: days,
            goal: goals.dailyGoal,
            restWeekdays: goals.restWeekdays,
            joinedDate: model.profile.joinedDate
        )?.headline
        let weekday = Calendar.current.component(.weekday, from: Date())
        await PaperNotifications.shared.refresh(
            todayHeadline: headline,
            todaySteps: model.steps.todaySteps,
            goal: goals.dailyGoal,
            isRestDay: goals.restWeekdays.contains(weekday)
        )
    }
}

// MARK: - Tab bar

struct PaperTabBar: View {
    @Binding var selection: PaperTab

    var body: some View {
        VStack(spacing: 0) {
            DoubleRule()
            HStack(spacing: 0) {
                ForEach(PaperTab.allCases) { tab in
                    Button {
                        withAnimation(.easeOut(duration: 0.2)) { selection = tab }
                    } label: {
                        VStack(spacing: 3) {
                            Image(systemName: tab.symbol)
                                .font(.system(size: 20, weight: .regular))
                            Text(tab.title)
                                .font(Paper.Typeface.body(11, weight: .extraBold, relativeTo: .caption2))
                        }
                        .foregroundStyle(selection == tab ? Paper.Ink.rose : Paper.Ink.inkQuiet)
                        .frame(maxWidth: .infinity, minHeight: Paper.Space.tapTarget)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PressButtonStyle(sound: .rustle))
                    .accessibilityAddTraits(selection == tab ? [.isSelected] : [])
                }
            }
            .padding(.top, 8)
            .padding(.bottom, 4)
        }
        .background(Paper.Ink.paper.ignoresSafeArea(edges: .bottom))
    }
}

// MARK: - Placeholder

/// A styled stand-in until each section's real screen arrives.
struct SectionPlaceholder: View {
    var section: String
    var note: String

    var body: some View {
        ScrollView {
            VStack(spacing: Paper.Space.section) {
                VStack(spacing: 6) {
                    Masthead(size: 40)
                    DatelineBar(leading: Date().formatted(.dateTime.weekday(.wide).month(.abbreviated).day()),
                                center: section,
                                trailing: "Vol. 2")
                }
                PipView(size: 90)
                    .padding(.top, 12)
                Text("Stop the Presses!")
                    .font(Paper.Typeface.headline(28))
                    .foregroundStyle(Paper.Ink.ink)
                Text(note)
                    .font(Paper.Typeface.italic(15))
                    .foregroundStyle(Paper.Ink.inkSoft)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, Paper.Space.pageSide)
            .padding(.top, 12)
        }
    }
}

#Preview("v2 app") {
    V2RootView()
}
