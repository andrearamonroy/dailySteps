//
//  GoalView.swift
//  dailySteps v2
//
//  Page A2, The Editor's Desk. Opened from "Change your goal" on the Front Page
//  and from "Edit goal" on the Press Pass.
//

import SwiftUI

struct GoalView: View {
    /// Where the back link returns to, e.g. "Front Page" or "Press Pass".
    var backTitle: String = "Front Page"

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: GoalViewModel?

    var body: some View {
        Group {
            if let viewModel {
                content(viewModel)
            } else {
                Color.clear
            }
        }
        .paperBackground()
        .toolbar(.hidden, for: .navigationBar)
        .task {
            if viewModel == nil {
                let created = GoalViewModel(model: model)
                viewModel = created
                await created.load()
            }
        }
    }

    private func content(_ viewModel: GoalViewModel) -> some View {
        ZStack {
            page(viewModel)
            if viewModel.isApproved {
                GoalApprovedPopup(
                    goal: viewModel.draftGoal,
                    backTitle: backTitle,
                    onBack: { dismiss() },
                    onStay: { withAnimation(.easeOut(duration: 0.2)) { viewModel.dismissApproval() } }
                )
                .transition(.opacity)
                .zIndex(1)
            }
        }
        .animation(.easeOut(duration: 0.2), value: viewModel.isApproved)
    }

    private func page(_ viewModel: GoalViewModel) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Button {
                    dismiss()
                } label: {
                    Label(backTitle, systemImage: "chevron.left")
                        .font(Paper.Typeface.body(13, weight: .extraBold))
                        .foregroundStyle(Paper.Ink.ink)
                        .frame(minHeight: Paper.Space.tapTarget)
                }
                .buttonStyle(PressButtonStyle(sound: .rustle))

                VStack(spacing: 6) {
                    Masthead(size: 30)
                    DatelineBar(leading: "Page A2", center: "The Editor's Desk",
                                trailing: Date().formatted(.dateTime.month(.abbreviated).day()))
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("How Many Steps Should Tomorrow's Paper Need?")
                        .font(Paper.Typeface.headline(28))
                        .foregroundStyle(Paper.Ink.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Text("Your goal decides when the front page goes to print.")
                        .font(Paper.Typeface.italic(14))
                        .foregroundStyle(Paper.Ink.inkSoft)
                }
                .padding(.top, 16)

                GoalPicker(viewModel: viewModel)
                    .padding(.top, 16)

                presets(viewModel)
                    .padding(.top, 16)

                pipBox(viewModel)
                    .padding(.top, 16)

                approveArea(viewModel)
                    .padding(.top, 18)
            }
            .padding(.horizontal, Paper.Space.pageSide)
            .padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
    }

    private func presets(_ viewModel: GoalViewModel) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Kicker(text: "Or pick an edition", color: Paper.Ink.inkQuiet)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(GoalViewModel.presets) { preset in
                    let isSelected = viewModel.draftGoal == preset.steps
                    Button {
                        viewModel.choose(preset)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(preset.steps.formatted())
                                .font(Paper.Typeface.headline(18))
                            Text(preset.name)
                                .font(Paper.Typeface.body(12, weight: .bold))
                                .multilineTextAlignment(.leading)
                        }
                        .foregroundStyle(isSelected ? Color.white : Paper.Ink.ink)
                        .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
                        .padding(.horizontal, 10)
                        .background(RoundedRectangle(cornerRadius: Paper.Space.corner).fill(isSelected ? Paper.Ink.ink : Paper.Ink.card))
                        .overlay(RoundedRectangle(cornerRadius: Paper.Space.corner).stroke(Paper.Ink.ink, lineWidth: 1.5))
                    }
                    .buttonStyle(PressButtonStyle())
                    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                }
            }
        }
    }

    private func pipBox(_ viewModel: GoalViewModel) -> some View {
        HStack(alignment: .center, spacing: 10) {
            PipView(size: 40)
            VStack(alignment: .leading, spacing: 6) {
                if let suggestion = viewModel.pipSuggestion {
                    Text("Pip suggests \(suggestion.formatted()).")
                        .font(Paper.Typeface.body(13, weight: .extraBold))
                        .foregroundStyle(Paper.Ink.lavenderInk)
                }
                Text(viewModel.pipNote)
                    .font(Paper.Typeface.body(13))
                    .foregroundStyle(Paper.Ink.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if viewModel.pipSuggestion != nil {
                    Button("Use Pip's pick") { viewModel.usePipSuggestion() }
                        .font(Paper.Typeface.body(12, weight: .extraBold))
                        .foregroundStyle(Paper.Ink.lavenderInk)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 36)
                        .background(Capsule().fill(Paper.Ink.card))
                        .overlay(Capsule().stroke(Paper.Ink.lavenderInk, lineWidth: 1))
                        .buttonStyle(PressButtonStyle())
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .noteBox(fill: Paper.Ink.lavender, border: Paper.Ink.lavenderInk)
    }

    private func approveArea(_ viewModel: GoalViewModel) -> some View {
        VStack(spacing: 12) {
            Button("Approve for print") {
                viewModel.approve()
                Haptics.success()
            }
            .buttonStyle(PrimaryPaperButtonStyle(sound: .tick))
            .disabled(!viewModel.hasChanges)
            .opacity(viewModel.hasChanges ? 1 : 0.5)

            if !viewModel.hasChanges {
                Text("This is your current goal. Change it above to approve a new one.")
                    .font(Paper.Typeface.body(12))
                    .foregroundStyle(Paper.Ink.inkSoft)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// Shown in the middle of the screen after approving, wherever the page is scrolled.
struct GoalApprovedPopup: View {
    let goal: Int
    let backTitle: String
    let onBack: () -> Void
    let onStay: () -> Void

    @State private var isShown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Color.black.opacity(0.35)
                .ignoresSafeArea()
                .onTapGesture(perform: onStay)
                .accessibilityHidden(true)

            VStack(spacing: 14) {
                PipView(size: 64)
                Stamp(text: "Goal Approved: \(goal.formatted())")
                Text("Tomorrow's paper goes to print at \(goal.formatted()) steps.")
                    .font(Paper.Typeface.italic(15))
                    .foregroundStyle(Paper.Ink.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Logged in your goal history on the Press Pass.")
                    .font(Paper.Typeface.body(12))
                    .foregroundStyle(Paper.Ink.inkSoft)
                    .multilineTextAlignment(.center)
                Button("Back to the \(backTitle.lowercased())", action: onBack)
                    .buttonStyle(PrimaryPaperButtonStyle(sound: .rustle))
                    .padding(.top, 4)
                Button(action: onStay) {
                    Text("Stay on this page")
                        .font(Paper.Typeface.italicBold(14))
                        .underline()
                        .foregroundStyle(Paper.Ink.ink)
                        .frame(minHeight: 36)
                }
                .buttonStyle(PressButtonStyle())
            }
            .padding(22)
            .background(RoundedRectangle(cornerRadius: 12).fill(Paper.Ink.paper))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Paper.Ink.ink, lineWidth: 1.5))
            .shadow(color: Paper.Ink.ink.opacity(0.2), radius: 16, y: 6)
            .padding(.horizontal, 28)
            .scaleEffect(isShown || reduceMotion ? 1 : 0.9)
            .opacity(isShown || reduceMotion ? 1 : 0)
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
        }
        .onAppear {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) { isShown = true }
        }
    }
}

/// The big number with − and + buttons, and the columns it will take to print.
struct GoalPicker: View {
    let viewModel: GoalViewModel

    var body: some View {
        VStack(spacing: 10) {
            DoubleRule()
            Kicker(text: "Daily goal", color: Paper.Ink.inkQuiet)
            HStack(spacing: 18) {
                roundButton(symbol: "minus", label: "Lower goal by 500 steps") { viewModel.decrease() }
                VStack(spacing: 0) {
                    Text(viewModel.draftGoal.formatted())
                        .font(Paper.Typeface.headline(50))
                        .foregroundStyle(Paper.Ink.rose)
                        .contentTransition(.numericText(value: Double(viewModel.draftGoal)))
                        .animation(.snappy, value: viewModel.draftGoal)
                    Text("steps a day")
                        .font(Paper.Typeface.body(13, weight: .extraBold))
                        .foregroundStyle(Paper.Ink.inkSoft)
                }
                .frame(minWidth: 150)
                .accessibilityElement(children: .combine)
                roundButton(symbol: "plus", label: "Raise goal by 500 steps") { viewModel.increase() }
            }
            TypeColumnsProgress(steps: viewModel.draftGoal, goal: viewModel.draftGoal, lineHeight: 3)
                .frame(maxWidth: CGFloat(viewModel.columnCount) * 22)
                .animation(.snappy, value: viewModel.draftGoal)
                .accessibilityHidden(true)
            Text(viewModel.columnsText)
                .font(Paper.Typeface.body(12))
                .foregroundStyle(Paper.Ink.inkSoft)
                .multilineTextAlignment(.center)
            DoubleRule()
        }
    }

    private func roundButton(symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(Paper.Ink.ink)
                .frame(width: 52, height: 52)
                .background(Circle().fill(Paper.Ink.card))
                .overlay(Circle().stroke(Paper.Ink.ink, lineWidth: 1.5))
        }
        .buttonStyle(PressButtonStyle())
        .accessibilityLabel(label)
    }
}

#Preview("Set Your Goal") {
    GoalPreviewHost()
}

private struct GoalPreviewHost: View {
    init() { FontRegistrar.registerAll() }
    var body: some View {
        NavigationStack { GoalView() }
            .environment(AppModel.preview())
    }
}
