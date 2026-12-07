//
//  MeView.swift
//  dailySteps v2
//
//  The Me tab: your Press Pass, goal, rest days and goal history.
//

import SwiftUI
import Charts

/// The Me tab: pages turn with a page curl (see BookStack).
struct MeScreen: View {
    var body: some View {
        BookStack { MeHome() }
    }
}

struct MeHome: View {
    @Environment(AppModel.self) private var model
    @State private var viewModel: ProfileViewModel?

    var body: some View {
        Group {
            if let viewModel {
                MeView(viewModel: viewModel)
            } else {
                Paper.Ink.paper.ignoresSafeArea()
            }
        }
        .task {
            if viewModel == nil {
                let created = ProfileViewModel(model: model)
                viewModel = created
                await created.load()
            }
        }
    }
}

struct MeView: View {
    let viewModel: ProfileViewModel
    @Environment(\.book) private var book

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                VStack(spacing: 6) {
                    Masthead(size: 38)
                    DatelineBar(leading: "Staff only", center: "Your Press Pass",
                                trailing: Date().formatted(.dateTime.month(.abbreviated).day()))
                }

                PressPassCard(viewModel: viewModel)
                    .padding(.top, 16)

                goalSection
                    .padding(.top, 18)

                RestDaysSection(viewModel: viewModel)
                    .padding(.top, 18)

                GoalHistorySection(viewModel: viewModel)
                    .padding(.top, 20)

                HStack(alignment: .top, spacing: 10) {
                    ReplayTourButton()
                    Spacer(minLength: 0)
                    RateAppButton()
                }
                .padding(.top, 24)

                #if DEBUG
                DebugReplaySection()
                    .padding(.top, 24)
                #endif
            }
            .padding(.horizontal, Paper.Space.pageSide)
            .padding(.top, 14)
            .padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
        .paperBackground()
    }

    private var goalSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            DoubleRule()
            HStack(alignment: .firstTextBaseline) {
                Text("Your Step Goal")
                    .font(Paper.Typeface.italicBold(19))
                    .foregroundStyle(Paper.Ink.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if let since = viewModel.goalSinceText {
                    Kicker(text: since, color: Paper.Ink.inkQuiet)
                }
            }
            HStack(alignment: .center) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(viewModel.goal.formatted())
                        .font(Paper.Typeface.headline(40))
                        .foregroundStyle(Paper.Ink.rose)
                    Text("steps a day")
                        .font(Paper.Typeface.body(14, weight: .extraBold))
                        .foregroundStyle(Paper.Ink.inkSoft)
                }
                .accessibilityElement(children: .combine)
                Spacer()
                Button {
                    book?.push { GoalView(backTitle: "Press Pass") }
                } label: {
                    Text("Edit goal \u{203A}")
                }
                .buttonStyle(TicketButtonStyle(sound: .rustle))
            }
        }
    }
}

/// "Rate the paper": opens the App Store's Write a Review screen.
struct RateAppButton: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        if let url = AppStoreConfig.writeReviewURL {
            Button("Rate the paper \u{2605}") { openURL(url) }
                .buttonStyle(TicketButtonStyle(fill: Paper.Ink.blush, sound: .stamp))
                .accessibilityLabel("Rate The Daily Steps on the App Store")
        }
    }
}

/// Brings back Pip's tips the next time the Front Page opens.
struct ReplayTourButton: View {
    @AppStorage(PipTourStorage.doneKey) private var tourDone = false
    @State private var queued = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button("Replay Pip's tips \u{203A}") {
                tourDone = false
                queued = true
            }
            .buttonStyle(TicketButtonStyle(fill: Paper.Ink.butter, ink: Paper.Ink.butterInk))
            if queued {
                Text("Pip will show you around next time you open the Front Page.")
                    .font(Paper.Typeface.body(12))
                    .foregroundStyle(Paper.Ink.inkSoft)
            }
        }
    }
}

#if DEBUG
/// Debug builds only: replay the intro or the update welcome while testing.
struct DebugReplaySection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let mock = model.profile as? DebugReplayable {
            VStack(alignment: .leading, spacing: 8) {
                Kicker(text: "Testing only", color: Paper.Ink.inkQuiet)
                HStack(spacing: 8) {
                    Button("Replay intro") { mock.replay(asNewUser: true) }
                        .buttonStyle(ChipButtonStyle(isSelected: false))
                    Button("Replay update welcome") { mock.replay(asNewUser: false) }
                        .buttonStyle(ChipButtonStyle(isSelected: false))
                }
            }
        }
    }
}
#endif

// MARK: - Press Pass card

struct PressPassCard: View {
    let viewModel: ProfileViewModel

    var body: some View {
        HStack(spacing: 14) {
            Text(viewModel.initials)
                .font(Paper.Typeface.headline(26))
                .foregroundStyle(Paper.Ink.ink)
                .frame(width: 64, height: 64)
                .background(RoundedRectangle(cornerRadius: 6).fill(Paper.Ink.sky))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Paper.Ink.ink, lineWidth: 1.5))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(viewModel.name)
                    .font(Paper.Typeface.headline(20))
                    .foregroundStyle(Paper.Ink.ink)
                Text(viewModel.sinceText)
                    .font(Paper.Typeface.body(12))
                    .foregroundStyle(Paper.Ink.inkSoft)
                Text(viewModel.frontPagesText)
                    .font(Paper.Typeface.body(12))
                    .foregroundStyle(Paper.Ink.inkSoft)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 8).fill(Paper.Ink.card))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Paper.Ink.ink, lineWidth: 1.5))
        .overlay(alignment: .topTrailing) {
            Text("PRESS")
                .font(Paper.Typeface.body(10, weight: .extraBold, relativeTo: .caption2))
                .tracking(1)
                .foregroundStyle(.white)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(RoundedRectangle(cornerRadius: 3).fill(Paper.Ink.rose))
                .padding(10)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Press Pass. \(viewModel.name). \(viewModel.sinceText). \(viewModel.frontPagesText).")
    }
}

// MARK: - Rest days

struct RestDaysSection: View {
    let viewModel: ProfileViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ThinRule(color: Paper.Ink.ink)
            HStack(alignment: .firstTextBaseline) {
                Text("Rest Days")
                    .font(Paper.Typeface.italicBold(17))
                    .foregroundStyle(Paper.Ink.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Kicker(text: viewModel.restCountText, color: Paper.Ink.inkQuiet)
            }
            Text("On rest days the paper still prints and your streak is safe. Pip runs a cozy Day Off edition instead.")
                .font(Paper.Typeface.body(12))
                .foregroundStyle(Paper.Ink.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 5) {
                ForEach(viewModel.weekdays) { day in
                    let isRest = viewModel.isRestDay(day.number)
                    Button {
                        viewModel.toggleRestDay(day.number)
                    } label: {
                        Text(day.letter)
                            .font(Paper.Typeface.body(13, weight: .extraBold))
                            .foregroundStyle(Paper.Ink.ink)
                            .frame(maxWidth: .infinity, minHeight: Paper.Space.tapTarget)
                            .background(RoundedRectangle(cornerRadius: Paper.Space.corner).fill(isRest ? Color(paperHex: 0x8CCBA9) : Paper.Ink.card))
                            .overlay(RoundedRectangle(cornerRadius: Paper.Space.corner).stroke(Paper.Ink.ink, lineWidth: 1.5))
                    }
                    .buttonStyle(RaisedButtonStyle(sound: .stamp))
                    .accessibilityLabel(day.name)
                    .accessibilityValue(isRest ? "Rest day" : "Walking day")
                    .accessibilityAddTraits(isRest ? [.isSelected] : [])
                }
            }
        }
    }
}

// MARK: - Goal history

/// The goal history chart before there's a week of steps: your goal as a dashed line,
/// a faint sketch of where your weekly average will go, and a note from the editor.
struct GhostGoalChart: View {
    let goal: Int

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            ZStack(alignment: .topLeading) {
                // Your goal, across the middle
                Path { path in
                    path.move(to: CGPoint(x: 0, y: h * 0.38))
                    path.addLine(to: CGPoint(x: w, y: h * 0.38))
                }
                .stroke(Paper.Ink.rose.opacity(0.8), style: StrokeStyle(lineWidth: 2.5, dash: [6, 4]))
                Text("\(goal.formatted()) goal")
                    .font(Paper.Typeface.body(10, weight: .extraBold, relativeTo: .caption2))
                    .foregroundStyle(Paper.Ink.rose)
                    .position(x: w - 34, y: h * 0.38 - 10)

                // Where your weekly average will be drawn
                Path { path in
                    let points: [CGFloat] = [0.72, 0.6, 0.66, 0.48, 0.54, 0.4, 0.44]
                    for (index, y) in points.enumerated() {
                        let point = CGPoint(x: w * CGFloat(index) / CGFloat(points.count - 1), y: h * y)
                        if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
                    }
                }
                .stroke(Paper.Ink.faded.opacity(0.45), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [2, 5]))

                VStack(spacing: 4) {
                    Text("Your line starts here")
                        .font(Paper.Typeface.title(17))
                        .foregroundStyle(Paper.Ink.ink)
                    Text("After your first week of walks, Pip plots your weekly average against your goal.")
                        .font(Paper.Typeface.body(12))
                        .foregroundStyle(Paper.Ink.inkSoft)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(RoundedRectangle(cornerRadius: 8).fill(Paper.Ink.paper))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Paper.Ink.ink, lineWidth: 1.2))
                .padding(.horizontal, 24)
                .frame(width: w, height: h * 0.62)
                .offset(y: h * 0.38)
            }
        }
        .overlay(alignment: .bottom) { ThinRule() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("No weekly averages yet. After your first week of walks, Pip plots your weekly average against your \(goal.formatted()) step goal.")
    }
}

struct GoalHistorySection: View {
    let viewModel: ProfileViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            DoubleRule()
            HStack(alignment: .firstTextBaseline) {
                Text("Goal History")
                    .font(Paper.Typeface.italicBold(19))
                    .foregroundStyle(Paper.Ink.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Kicker(text: "Last 3 months", color: Paper.Ink.inkQuiet)
            }

            HStack(spacing: 14) {
                legendLine(color: Paper.Ink.ink, dashed: false, label: "Your weekly average")
                legendLine(color: Paper.Ink.rose, dashed: true, label: "Your goal")
            }

            if viewModel.weeks.isEmpty {
                GhostGoalChart(goal: viewModel.goal)
                    .frame(height: 200)
            } else {
                chart
                    .frame(height: 200)

                HStack(spacing: 14) {
                    (Text("\u{25B2} ").foregroundStyle(Paper.Ink.mintInk) + Text("raised: steps went up"))
                    (Text("\u{25BC} ").foregroundStyle(Paper.Ink.rose) + Text("lowered: steps went down"))
                }
                .font(Paper.Typeface.body(11, weight: .bold, relativeTo: .caption))
                .foregroundStyle(Paper.Ink.inkSoft)
            }

            VStack(spacing: 0) {
                ThinRule(color: Paper.Ink.ink, weight: 2)
                ForEach(viewModel.historyNewestFirst) { change in
                    GoalChangeRow(change: change, reason: viewModel.reason(for: change))
                }
            }

            Text(viewModel.pipNote)
                .font(Paper.Typeface.italic(13))
                .foregroundStyle(Paper.Ink.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var chart: some View {
        Chart {
            ForEach(viewModel.weeks) { week in
                LineMark(
                    x: .value("Week", week.start),
                    y: .value("Steps", week.average),
                    series: .value("Line", "Weekly average")
                )
                .foregroundStyle(Paper.Ink.ink)
                .lineStyle(StrokeStyle(lineWidth: 2))
                .symbol {
                    Circle().fill(Paper.Ink.ink).frame(width: 5, height: 5)
                }
            }
            ForEach(viewModel.goalLine) { point in
                LineMark(
                    x: .value("Week", point.date),
                    y: .value("Steps", point.goal),
                    series: .value("Line", "Goal")
                )
                .foregroundStyle(Paper.Ink.rose)
                .lineStyle(StrokeStyle(lineWidth: 2.5, dash: [6, 4]))
                .interpolationMethod(.stepEnd)
            }
            ForEach(viewModel.changesInChart) { change in
                PointMark(
                    x: .value("Week", change.date),
                    y: .value("Steps", change.newGoal)
                )
                .symbol {
                    Image(systemName: change.direction == .down ? "arrowtriangle.down.fill" : "arrowtriangle.up.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(change.direction == .down ? Paper.Ink.rose : Paper.Ink.mintInk)
                }
            }
        }
        .chartYScale(domain: viewModel.chartRange)
        .chartLegend(.hidden)
        .chartXAxis {
            AxisMarks(values: .stride(by: .month)) { _ in
                AxisGridLine().foregroundStyle(Paper.Ink.rule)
                AxisValueLabel(format: .dateTime.month(.abbreviated))
                    .font(Paper.Typeface.body(10, weight: .bold, relativeTo: .caption2))
                    .foregroundStyle(Paper.Ink.inkQuiet)
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .stride(by: 1_000)) { value in
                AxisGridLine().foregroundStyle(Paper.Ink.rule)
                AxisValueLabel {
                    if let steps = value.as(Int.self) {
                        Text("\(steps / 1_000)k")
                            .font(Paper.Typeface.body(10, weight: .bold, relativeTo: .caption2))
                            .foregroundStyle(Paper.Ink.inkQuiet)
                    }
                }
            }
        }
        .accessibilityLabel("Chart of your weekly average steps and your step goal over the last three months")
    }

    private func legendLine(color: Color, dashed: Bool, label: String) -> some View {
        HStack(spacing: 5) {
            Path { path in
                path.move(to: CGPoint(x: 0, y: 1.5))
                path.addLine(to: CGPoint(x: 16, y: 1.5))
            }
            .stroke(color, style: StrokeStyle(lineWidth: 2.5, dash: dashed ? [4, 3] : []))
            .frame(width: 16, height: 3)
            Text(label)
                .font(Paper.Typeface.body(11, weight: .bold, relativeTo: .caption))
                .foregroundStyle(Paper.Ink.inkSoft)
        }
    }
}

struct GoalChangeRow: View {
    let change: GoalChangeRecord
    let reason: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text(change.date.formatted(.dateTime.month(.abbreviated).day()).uppercased())
                .font(Paper.Typeface.body(11, weight: .extraBold, relativeTo: .caption))
                .foregroundStyle(Paper.Ink.inkQuiet)
                .frame(width: 50, alignment: .leading)
                .padding(.top, 3)
            VStack(alignment: .leading, spacing: 2) {
                Text(changeText)
                    .font(Paper.Typeface.title(15))
                    .foregroundStyle(Paper.Ink.ink)
                if !reason.isEmpty {
                    Text(reason)
                        .font(Paper.Typeface.body(12))
                        .foregroundStyle(Paper.Ink.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 4)
            Text(badge.text)
                .font(Paper.Typeface.body(11, weight: .extraBold, relativeTo: .caption))
                .foregroundStyle(badge.ink)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(RoundedRectangle(cornerRadius: 4).fill(badge.fill))
        }
        .padding(.vertical, 9)
        .overlay(alignment: .bottom) { ThinRule() }
        .accessibilityElement(children: .combine)
    }

    private var changeText: String {
        if let old = change.oldGoal {
            return "\(old.formatted()) \u{2192} \(change.newGoal.formatted())"
        }
        return "Set to \(change.newGoal.formatted())"
    }

    private var badge: (text: String, fill: Color, ink: Color) {
        switch change.direction {
        case .up: return ("\u{25B2} Steps up", Paper.Ink.mint, Paper.Ink.mintInk)
        case .down: return ("\u{25BC} Steps down", Paper.Ink.blush, Color(paperHex: 0x9E3550))
        case .first: return ("\u{2605} First goal", Paper.Ink.butter, Paper.Ink.butterInk)
        }
    }
}

#Preview("Me") {
    MePreviewHost()
}

private struct MePreviewHost: View {
    init() { FontRegistrar.registerAll() }
    var body: some View {
        MeScreen()
            .environment(AppModel.preview())
    }
}
