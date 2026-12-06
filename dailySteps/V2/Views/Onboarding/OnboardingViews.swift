//
//  OnboardingViews.swift
//  dailySteps v2
//
//  Intro 1 (name), Intro 2 (goal and the 7 AM paper), and the "Extra! Extra!"
//  welcome that updating v1 users see once instead.
//

import SwiftUI
import UIKit

// MARK: - New users

struct OnboardingFlow: View {
    @Environment(AppModel.self) private var model
    @State private var viewModel: OnboardingViewModel?

    var body: some View {
        Group {
            if let viewModel {
                switch viewModel.step {
                case .name:
                    IntroNameView(viewModel: viewModel)
                        .transition(.asymmetric(insertion: .move(edge: .leading), removal: .move(edge: .leading)))
                case .goal:
                    IntroGoalView(viewModel: viewModel)
                        .transition(.asymmetric(insertion: .move(edge: .trailing), removal: .move(edge: .trailing)))
                }
            } else {
                Paper.Ink.paper.ignoresSafeArea()
            }
        }
        .animation(.easeInOut(duration: 0.35), value: viewModel?.step)
        .task {
            if viewModel == nil {
                let created = OnboardingViewModel(model: model)
                viewModel = created
                await created.load()
            }
        }
    }
}

/// Intro 1: "Welcome to the Newsroom!" and the name for the Press Pass.
struct IntroNameView: View {
    @Bindable var viewModel: OnboardingViewModel
    @FocusState private var nameFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(spacing: 6) {
                Masthead(size: 40)
                DatelineBar(leading: "Est. today", center: "Now hiring", trailing: "Free")
            }

            VStack(spacing: 14) {
                VStack(spacing: 6) {
                    PipView(size: 92)
                    PipNameTag()
                }
                Text("Welcome to the Newsroom!")
                    .font(Paper.Typeface.headline(30))
                    .foregroundStyle(Paper.Ink.ink)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Text("I'm Pip, the staff pigeon. Every day you walk, I write a paper about it. First, our new reporter needs a name.")
                    .font(Paper.Typeface.italic(16))
                    .foregroundStyle(Paper.Ink.inkSoft)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 24)

            VStack(alignment: .leading, spacing: 8) {
                Text("WHAT SHOULD WE PRINT ON YOUR PRESS PASS?")
                    .font(Paper.Typeface.body(11, weight: .extraBold, relativeTo: .caption))
                    .tracking(1)
                    .foregroundStyle(Paper.Ink.inkQuiet)
                TextField("Your name", text: $viewModel.name)
                    .font(Paper.Typeface.title(26))
                    .foregroundStyle(Paper.Ink.ink)
                    .textContentType(.givenName)
                    .submitLabel(.next)
                    .focused($nameFocused)
                    .onSubmit { viewModel.goToGoal() }
                    .frame(minHeight: 52)
                    .overlay(alignment: .bottom) { ThinRule(color: Paper.Ink.ink, weight: 2) }
            }
            .padding(.top, 24)

            VStack(alignment: .leading, spacing: 6) {
                Kicker(text: "How it will look", color: Paper.Ink.inkQuiet)
                Text(viewModel.previewHeadline)
                    .font(Paper.Typeface.headline(20))
                    .foregroundStyle(Paper.Ink.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Kicker(text: "By \(viewModel.bylineName), staff walker")
            }
            .padding(.vertical, 14)
            .overlay(alignment: .top) { ThinRule() }
            .overlay(alignment: .bottom) { ThinRule() }
            .padding(.top, 20)

            Spacer(minLength: 16)

            Button("Next page \u{2192}") { viewModel.goToGoal() }
                .buttonStyle(PrimaryPaperButtonStyle(sound: .rustle))
                .disabled(!viewModel.canContinueFromName)
                .opacity(viewModel.canContinueFromName ? 1 : 0.5)
            PageDots(current: 1)
                .padding(.top, 14)
        }
        .padding(.horizontal, 22)
        .padding(.top, 20)
        .padding(.bottom, 24)
        .paperBackground()
        .onTapGesture { nameFocused = false }
    }
}

/// Intro 2: the first goal, and an invitation to the 7 AM paper.
struct IntroGoalView: View {
    let viewModel: OnboardingViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                VStack(spacing: 6) {
                    Masthead(size: 40)
                    DatelineBar(leading: "Page A2", center: "The Editor's Desk", trailing: "Day one")
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("How Many Steps Until Your First Front Page?")
                        .font(Paper.Typeface.headline(28))
                        .foregroundStyle(Paper.Ink.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Text("Hit your goal and tomorrow's paper goes to print. You can change it anytime.")
                        .font(Paper.Typeface.italic(15))
                        .foregroundStyle(Paper.Ink.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, 18)

                goalPicker.padding(.top, 16)
                presets.padding(.top, 14)

                HStack(spacing: 10) {
                    PipView(size: 40)
                    (Text("Pip's tip: ").bold().foregroundStyle(Paper.Ink.lavenderInk)
                     + Text("start a little easy. A goal you hit most days beats a big one you miss."))
                        .font(Paper.Typeface.body(13))
                        .foregroundStyle(Paper.Ink.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .noteBox(fill: Paper.Ink.lavender, border: Paper.Ink.lavenderInk)
                .padding(.top, 14)

                finishArea.padding(.top, 18)

                HStack {
                    Button {
                        viewModel.backToName()
                    } label: {
                        Text("\u{2039} Back")
                    }
                    .buttonStyle(TicketButtonStyle(fill: Paper.Ink.card, ink: Paper.Ink.ink, sound: .rustle))
                    .opacity(viewModel.isHired ? 0 : 1)
                    .disabled(viewModel.isHired)
                    Spacer()
                    PageDots(current: 2)
                    Spacer()
                    Color.clear.frame(width: 50, height: 1)
                }
                .padding(.top, 10)
            }
            .padding(.horizontal, 22)
            .padding(.top, 20)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .paperBackground()
    }

    private var goalPicker: some View {
        VStack(spacing: 10) {
            DoubleRule()
            HStack(spacing: 18) {
                roundButton("minus", label: "Lower goal by 500 steps") { viewModel.decrease() }
                VStack(spacing: 0) {
                    Text(viewModel.goal.formatted())
                        .font(Paper.Typeface.headline(50))
                        .foregroundStyle(Paper.Ink.rose)
                        .contentTransition(.numericText(value: Double(viewModel.goal)))
                        .animation(.snappy, value: viewModel.goal)
                    Text("steps a day")
                        .font(Paper.Typeface.body(13, weight: .extraBold))
                        .foregroundStyle(Paper.Ink.inkSoft)
                }
                .frame(minWidth: 150)
                .accessibilityElement(children: .combine)
                roundButton("plus", label: "Raise goal by 500 steps") { viewModel.increase() }
            }
            Text(viewModel.columnsText)
                .font(Paper.Typeface.body(12))
                .foregroundStyle(Paper.Ink.inkSoft)
            DoubleRule()
        }
        .disabled(viewModel.isHired)
    }

    private var presets: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
            ForEach(OnboardingViewModel.presets) { preset in
                let isSelected = viewModel.goal == preset.steps
                Button {
                    viewModel.choose(preset)
                } label: {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(preset.steps.formatted()).font(Paper.Typeface.headline(17))
                        Text(preset.name).font(Paper.Typeface.body(11, weight: .bold))
                    }
                    .foregroundStyle(isSelected ? Color.white : Paper.Ink.ink)
                    .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
                    .padding(.horizontal, 10)
                    .background(RoundedRectangle(cornerRadius: Paper.Space.corner).fill(isSelected ? Paper.Ink.ink : Paper.Ink.card))
                    .overlay(RoundedRectangle(cornerRadius: Paper.Space.corner).stroke(Paper.Ink.ink, lineWidth: 1.5))
                }
                .buttonStyle(RaisedButtonStyle())
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
        }
        .disabled(viewModel.isHired)
    }

    @ViewBuilder
    private var finishArea: some View {
        if !viewModel.isHired {
            Button("Start the presses") {
                viewModel.startThePresses()
                Haptics.success()
            }
            .buttonStyle(PrimaryPaperButtonStyle(sound: .tick))
        } else {
            VStack(spacing: 14) {
                Stamp(text: "Hired! Presses Rolling")
                    .frame(maxWidth: .infinity)
                MorningPaperCard(viewModel: viewModel)
                Button("Read your first paper \u{2192}") { viewModel.finishIntro() }
                    .buttonStyle(PrimaryPaperButtonStyle(sound: .rustle, fill: Paper.Ink.ink))
            }
        }
    }

    private func roundButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(Paper.Ink.ink)
                .frame(width: 52, height: 52)
                .background(Circle().fill(Paper.Ink.card))
                .overlay(Circle().stroke(Paper.Ink.ink, lineWidth: 1.5))
        }
        .buttonStyle(RaisedButtonStyle(isCircle: true))
        .accessibilityLabel(label)
    }
}

/// "Want your paper at 7 AM?" Asks for notification permission with a reason first.
struct MorningPaperCard: View {
    let viewModel: OnboardingViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "newspaper")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Paper.Ink.butterInk)
                    .accessibilityHidden(true)
                Text("Your paper, delivered at 7 AM")
                    .font(Paper.Typeface.italicBold(17))
                    .foregroundStyle(Paper.Ink.ink)
            }
            Text("One notification each morning with your headline, and at most one evening nudge when you're close to your goal. Nothing else.")
                .font(Paper.Typeface.body(13))
                .foregroundStyle(Paper.Ink.ink)
                .fixedSize(horizontal: false, vertical: true)
            if viewModel.morningPaperIsOn {
                Label("Delivery is on", systemImage: "checkmark.circle.fill")
                    .font(Paper.Typeface.body(13, weight: .extraBold))
                    .foregroundStyle(Paper.Ink.mintInk)
            } else if viewModel.wantsMorningPaperQuestion {
                Button {
                    Task { await viewModel.askForMorningPaper() }
                } label: {
                    Text("Yes, deliver it")
                        .font(Paper.Typeface.body(14, weight: .extraBold))
                        .foregroundStyle(Paper.Ink.ink)
                        .frame(maxWidth: .infinity, minHeight: Paper.Space.tapTarget)
                        .background(RoundedRectangle(cornerRadius: Paper.Space.corner).fill(Paper.Ink.card))
                        .overlay(RoundedRectangle(cornerRadius: Paper.Space.corner).stroke(Paper.Ink.ink, lineWidth: 1.5))
                }
                .buttonStyle(RaisedButtonStyle(sound: .stamp))
            } else {
                Text("Notifications are off. You can turn them on in Settings anytime.")
                    .font(Paper.Typeface.body(12))
                    .foregroundStyle(Paper.Ink.inkSoft)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .noteBox(fill: Paper.Ink.butter, border: Paper.Ink.butterInk)
    }
}

struct PageDots: View {
    let current: Int

    var body: some View {
        HStack(spacing: 8) {
            Capsule().fill(current == 1 ? Paper.Ink.ink : Paper.Ink.rule).frame(width: 22, height: 4)
            Capsule().fill(current == 2 ? Paper.Ink.ink : Paper.Ink.rule).frame(width: 22, height: 4)
            Text("PAGE \(current) OF 2")
                .font(Paper.Typeface.body(11, weight: .extraBold, relativeTo: .caption))
                .tracking(1)
                .foregroundStyle(Paper.Ink.inkQuiet)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Page \(current) of 2")
    }
}

// MARK: - Updating v1 users

/// "Extra! Extra! The Daily Steps Has a New Look". Shown once to people updating from v1.
struct WhatsNewView: View {
    @Environment(AppModel.self) private var model
    @State private var viewModel: OnboardingViewModel?
    @State private var spun = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let items: [(title: String, detail: String, symbol: String)] = [
        ("Your life, on the front page", "Every morning, a fresh paper about yesterday's walk: headlines, comics and gossip.", "newspaper"),
        ("Back issues in the Archive", "Every past day is saved as a paper you can reread.", "archivebox"),
        ("Rest days that keep your streak", "Pick your rest days on the Press Pass. The paper still prints.", "bed.double"),
        ("Goal history", "See every goal change and the steps behind it.", "chart.xyaxis.line")
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                VStack(spacing: 6) {
                    Masthead(size: 36)
                    DatelineBar(leading: "Vol. 2 \u{00B7} No. 1", center: "Special edition", trailing: "Free")
                }

                VStack(spacing: 8) {
                    Text("EXTRA!\nEXTRA!")
                        .font(Paper.Typeface.headline(46))
                        .foregroundStyle(Paper.Ink.rose)
                        .multilineTextAlignment(.center)
                        .lineSpacing(-6)
                        .rotationEffect(.degrees(spun || reduceMotion ? 0 : -720))
                        .scaleEffect(spun || reduceMotion ? 1 : 0.05)
                        .opacity(spun || reduceMotion ? 1 : 0)
                        .accessibilityLabel("Extra! Extra!")
                    Text("The Daily Steps Has a New Look")
                        .font(Paper.Typeface.headline(25))
                        .foregroundStyle(Paper.Ink.ink)
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                    Text(viewModel?.welcomeBackLine ?? "")
                        .font(Paper.Typeface.italic(15))
                        .foregroundStyle(Paper.Ink.inkSoft)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(alignment: .center, spacing: 10) {
                        VStack(spacing: 4) {
                            PipView(size: 52)
                            PipNameTag()
                        }
                        Text("Meet Pip, our staff pigeon. He writes your paper every morning, chases the gossip and stars in the comics.")
                            .font(Paper.Typeface.body(13))
                            .foregroundStyle(Paper.Ink.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .noteBox(fill: Paper.Ink.lavender, border: Paper.Ink.lavenderInk)
                    .padding(.top, 8)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 16)

                VStack(spacing: 0) {
                    ThinRule(color: Paper.Ink.ink, weight: 2)
                    ForEach(items, id: \.title) { item in
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: item.symbol)
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(Paper.Ink.rose)
                                .frame(width: 24)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.title)
                                    .font(Paper.Typeface.title(15))
                                    .foregroundStyle(Paper.Ink.ink)
                                Text(item.detail)
                                    .font(Paper.Typeface.body(12))
                                    .foregroundStyle(Paper.Ink.inkSoft)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 9)
                        .overlay(alignment: .bottom) { ThinRule() }
                    }
                }
                .padding(.top, 14)

                if let viewModel {
                    MorningPaperCard(viewModel: viewModel)
                        .padding(.top, 14)
                    Button("Read today's paper \u{2192}") { viewModel.finishWhatsNew() }
                        .buttonStyle(PrimaryPaperButtonStyle(sound: .rustle))
                        .padding(.top, 16)
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 20)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .paperBackground()
        .task {
            if viewModel == nil {
                let created = OnboardingViewModel(model: model)
                viewModel = created
                await created.load()
            }
        }
        .task {
            // Wait until nothing is covering the app (a system popup makes it "inactive"),
            // so readers actually see "Extra! Extra!" spin in.
            await AppActivity.waitUntilActive()
            try? await Task.sleep(for: .milliseconds(350))
            withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.9)) { spun = true }
            SoundService.shared.play(.press)
        }
    }
}

#Preview("Intro") {
    OnboardingPreviewHost(showWhatsNew: false)
}

#Preview("Update welcome") {
    OnboardingPreviewHost(showWhatsNew: true)
}

private struct OnboardingPreviewHost: View {
    let showWhatsNew: Bool
    init(showWhatsNew: Bool) {
        self.showWhatsNew = showWhatsNew
        FontRegistrar.registerAll()
    }
    var body: some View {
        Group {
            if showWhatsNew { WhatsNewView() } else { OnboardingFlow() }
        }
        .environment(AppModel.preview())
    }
}

/// A little press-badge name tag that sits under Pip the first times readers meet him.
struct PipNameTag: View {
    var body: some View {
        Text("PIP \u{00B7} STAFF PIGEON")
            .font(Paper.Typeface.body(10, weight: .extraBold, relativeTo: .caption2))
            .tracking(1)
            .foregroundStyle(Paper.Ink.lavenderInk)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(RoundedRectangle(cornerRadius: 4).fill(Paper.Ink.lavender))
            .overlay(RoundedRectangle(cornerRadius: 4).stroke(Paper.Ink.lavenderInk, lineWidth: 1))
            .accessibilityLabel("Pip, staff pigeon")
    }
}

/// Helpers for starting animations only when the app is really on screen.
enum AppActivity {
    @MainActor
    static func waitUntilActive() async {
        while UIApplication.shared.applicationState != .active {
            try? await Task.sleep(for: .milliseconds(150))
            if Task.isCancelled { return }
        }
    }
}
