//
//  ArchiveView.swift
//  dailySteps v2
//
//  The Archive tab: This Week and By Month. Tap any day to reread its front page.
//

import SwiftUI
import Charts

/// The Archive tab: pages turn with a page curl (see BookStack).
struct ArchiveScreen: View {
    var body: some View {
        BookStack { ArchiveHome() }
    }
}

struct ArchiveHome: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @State private var viewModel: ArchiveViewModel?

    var body: some View {
        Group {
            if let viewModel {
                ArchiveView(viewModel: viewModel)
            } else {
                Paper.Ink.paper.ignoresSafeArea()
            }
        }
        .task {
            if viewModel == nil {
                let created = ArchiveViewModel(model: model)
                viewModel = created
                await created.load()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active, let viewModel {
                Task { await viewModel.load() }
            }
        }
    }
}

/// Opens a past day's front page with a page turn.
struct ArchiveDayLink<Label: View>: View {
    let summary: DaySummary
    let viewModel: ArchiveViewModel
    @ViewBuilder let label: () -> Label
    @Environment(\.book) private var book

    var body: some View {
        Button {
            guard let edition = viewModel.edition(for: summary) else { return }
            book?.push { PastEditionView(edition: edition, summary: summary) }
        } label: {
            label()
        }
    }
}

struct ArchiveView: View {
    @Bindable var viewModel: ArchiveViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                VStack(spacing: 6) {
                    Masthead(size: 38)
                    DatelineBar(leading: "Back issues", center: "The Archive",
                                trailing: Date().formatted(.dateTime.month(.abbreviated).day()))
                }

                SectionSwitch(selection: $viewModel.mode)
                    .padding(.top, 8)

                switch viewModel.mode {
                case .week:
                    WeekReview(viewModel: viewModel)
                        .padding(.top, 16)
                case .month:
                    MonthReview(viewModel: viewModel)
                        .padding(.top, 12)
                }
            }
            .padding(.horizontal, Paper.Space.pageSide)
            .padding(.top, 14)
            .padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
        .paperBackground()
    }
}

/// "This Week · By Month" as two italic section links, the current one underlined in rose.
struct SectionSwitch: View {
    @Binding var selection: ArchiveViewModel.Mode

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 18) {
                link(.week)
                Text("\u{00B7}")
                    .font(Paper.Typeface.italic(17))
                    .foregroundStyle(Paper.Ink.faded)
                    .accessibilityHidden(true)
                link(.month)
            }
            .frame(maxWidth: .infinity)
            ThinRule(color: Paper.Ink.ink)
        }
    }

    private func link(_ mode: ArchiveViewModel.Mode) -> some View {
        let isSelected = selection == mode
        return Button {
            withAnimation(.easeOut(duration: 0.2)) { selection = mode }
        } label: {
            Text(mode.rawValue)
                .font(Paper.Typeface.italicBold(17))
                .foregroundStyle(isSelected ? Paper.Ink.rose : Paper.Ink.inkQuiet)
                .padding(.horizontal, 2)
                .frame(minHeight: 40)
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(isSelected ? Paper.Ink.rose : Color.clear)
                        .frame(height: 2)
                }
        }
        .buttonStyle(PressButtonStyle(sound: .rustle))
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

// MARK: - This Week

struct WeekReview: View {
    let viewModel: ArchiveViewModel

    var body: some View {
        if viewModel.hasWeekHistory {
            filled
        } else {
            EmptyWeekReview(viewModel: viewModel)
        }
    }

    private var filled: some View {
        VStack(alignment: .leading, spacing: 0) {
            Kicker(text: "Week in review \u{00B7} \(viewModel.weekRangeText)",
                   color: Color(paperHex: 0x9E3550), background: Paper.Ink.blush)
            Text(Headline.highlighted(viewModel.weekHeadline))
                .font(Paper.Typeface.headline(28))
                .foregroundStyle(Paper.Ink.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)
                .accessibilityAddTraits(.isHeader)
            Text(viewModel.weekDeck)
                .font(Paper.Typeface.italic(15))
                .foregroundStyle(Paper.Ink.inkSoft)
                .padding(.top, 6)

            SectionHeader(title: "Day by Day", label: "Goal \(viewModel.goal.formatted())")
                .padding(.top, 16)
            weekChart
                .frame(height: 170)
                .padding(.top, 8)

            StatTriplet(items: [
                (viewModel.weekAverage.formatted(), "Daily avg", Paper.Ink.peach),
                (viewModel.goalsHitText, "Goals hit", Paper.Ink.mint),
                (viewModel.versusLastWeekText, "Vs last week", Paper.Ink.butter)
            ])
            .padding(.top, 16)

            SectionHeader(title: "This Week's Headlines", label: "Tap to reread")
                .padding(.top, 18)
            ForEach(viewModel.weekBars) { bar in
                if !bar.isOnFile {
                    // Before your first day with the paper.
                    HeadlineRow(label: bar.label.uppercased(), headline: "Before your first edition", value: "\u{2013}")
                        .opacity(0.4)
                } else if bar.steps == 0 {
                    // No steps on file: no paper printed that day.
                    HeadlineRow(label: bar.label.uppercased(), headline: "No edition on file", value: "\u{2013}")
                        .opacity(0.55)
                } else if let summary = viewModel.days.first(where: { $0.date == bar.date }) {
                    ArchiveDayLink(summary: summary, viewModel: viewModel) {
                        HeadlineRow(label: bar.label.uppercased(),
                                    headline: viewModel.edition(for: summary)?.headline ?? "",
                                    value: bar.steps.formatted(),
                                    highlight: bar.metGoal,
                                    isLink: true)
                    }
                    .buttonStyle(PressButtonStyle(sound: .rustle))
                }
            }

            HStack(alignment: .center, spacing: 10) {
                PipView(size: 40)
                (Text("Pip's forecast: ").bold().foregroundStyle(Paper.Ink.lavenderInk) + Text(viewModel.forecast))
                    .font(Paper.Typeface.body(13))
                    .foregroundStyle(Paper.Ink.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .noteBox(fill: Paper.Ink.lavender, border: Paper.Ink.lavenderInk)
            .padding(.top, 16)
        }
    }

    private var weekChart: some View {
        Chart {
            ForEach(viewModel.weekBars) { bar in
                BarMark(
                    x: .value("Day", bar.label),
                    y: .value("Steps", bar.steps),
                    width: .ratio(0.7)
                )
                .foregroundStyle(bar.isBest ? Paper.Ink.roseSoft : (bar.metGoal ? Paper.Ink.blush : Paper.Ink.columnOff))
                .cornerRadius(5)
                .annotation(position: .top, spacing: 3) {
                    Text(shortSteps(bar.steps))
                        .font(Paper.Typeface.body(10, weight: .extraBold, relativeTo: .caption2))
                        .foregroundStyle(Paper.Ink.inkSoft)
                }
            }
            RuleMark(y: .value("Goal", viewModel.goal))
                .foregroundStyle(Paper.Ink.faded)
                .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
        }
        .chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks { _ in
                AxisValueLabel()
                    .font(Paper.Typeface.body(11, weight: .extraBold, relativeTo: .caption))
                    .foregroundStyle(Paper.Ink.inkQuiet)
            }
        }
        .accessibilityLabel("Steps per day this week, with your goal line")
    }

    private func shortSteps(_ steps: Int) -> String {
        steps >= 1_000 ? (Double(steps) / 1_000).formatted(.number.precision(.fractionLength(1))) + "k" : steps.formatted()
    }
}

// MARK: - This Week, before there's any history

/// Shown until the week has at least one day with steps.
struct EmptyWeekReview: View {
    let viewModel: ArchiveViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Kicker(text: "Week in review \u{00B7} \(viewModel.weekRangeText)",
                   color: Color(paperHex: 0x9E3550), background: Paper.Ink.blush)
            Text("Your First Week Is Still at the Printer")
                .font(Paper.Typeface.headline(28))
                .foregroundStyle(Paper.Ink.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)
                .accessibilityAddTraits(.isHeader)
            Text("Pip has his notebook out and is waiting for your first walk")
                .font(Paper.Typeface.italic(15))
                .foregroundStyle(Paper.Ink.inkSoft)
                .padding(.top, 6)

            SectionHeader(title: "Day by Day", label: "Goal \(viewModel.goal.formatted())")
                .padding(.top, 16)
            GhostWeekChart(labels: viewModel.weekBars.map(\.label))
                .frame(height: 190)
                .padding(.top, 8)

            SectionHeader(title: "How the Archive Fills Up")
                .padding(.top, 18)
            HeadlineRow(label: "1", headline: "Take a walk today, any length", value: "", bigLabel: true)
            HeadlineRow(label: "2", headline: "Read tomorrow morning's paper: that's your first front page", value: "", bigLabel: true)
            HeadlineRow(label: "3", headline: "Keep it up for a week and your Week in Review prints here", value: "", bigLabel: true)

            HStack(alignment: .center, spacing: 10) {
                PipView(size: 40)
                (Text("Pip's forecast: ").bold().foregroundStyle(Paper.Ink.lavenderInk)
                 + Text("The presses are warm. All they need is a walk and a reader."))
                    .font(Paper.Typeface.body(13))
                    .foregroundStyle(Paper.Ink.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .noteBox(fill: Paper.Ink.lavender, border: Paper.Ink.lavenderInk)
            .padding(.top, 16)
        }
    }
}

/// Dashed outline bars with a note on top: the week chart before it has any data.
struct GhostWeekChart: View {
    let labels: [String]
    private let heights: [CGFloat] = [0.35, 0.55, 0.42, 0.7, 0.5, 0.82, 0.6]

    var body: some View {
        VStack(spacing: 6) {
            GeometryReader { proxy in
                HStack(alignment: .bottom, spacing: 10) {
                    ForEach(Array(labels.enumerated()), id: \.offset) { index, _ in
                        RoundedRectangle(cornerRadius: 5)
                            .fill(Paper.Ink.columnOff.opacity(0.35))
                            .overlay(
                                RoundedRectangle(cornerRadius: 5)
                                    .strokeBorder(Paper.Ink.faded.opacity(0.6), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                            )
                            .frame(height: proxy.size.height * heights[index % heights.count])
                            .frame(maxWidth: .infinity)
                    }
                }
                .frame(maxHeight: .infinity, alignment: .bottom)
            }
            .overlay {
                VStack(spacing: 4) {
                    Text("No steps on file yet")
                        .font(Paper.Typeface.title(17))
                        .foregroundStyle(Paper.Ink.ink)
                    Text("Walk today and your first bar prints in tomorrow's paper.")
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
            }
            HStack(spacing: 10) {
                ForEach(Array(labels.enumerated()), id: \.offset) { _, label in
                    Text(label)
                        .font(Paper.Typeface.body(11, weight: .extraBold, relativeTo: .caption))
                        .foregroundStyle(Paper.Ink.inkQuiet)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("No steps on file yet. Walk today and your first bar prints in tomorrow's paper.")
    }
}

// MARK: - By Month

struct MonthReview: View {
    let viewModel: ArchiveViewModel

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 5), count: 7)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                monthArrow(title: "\u{2039} Prev", enabled: viewModel.canGoToPreviousMonth, label: "Previous month") {
                    viewModel.previousMonth()
                }
                Spacer()
                Text(viewModel.monthTitle)
                    .font(Paper.Typeface.headline(24))
                    .foregroundStyle(Paper.Ink.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                monthArrow(title: "Next \u{203A}", enabled: viewModel.canGoToNextMonth, label: "Next month") {
                    viewModel.nextMonth()
                }
            }

            Text(Headline.highlighted(viewModel.monthHeadline))
                .font(Paper.Typeface.headline(22))
                .foregroundStyle(Paper.Ink.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)
            Text("BY PIP, STAFF PIGEON")
                .font(Paper.Typeface.body(11, weight: .extraBold, relativeTo: .caption))
                .tracking(0.8)
                .foregroundStyle(Paper.Ink.inkQuiet)
                .padding(.top, 4)

            LazyVGrid(columns: columns, spacing: 5) {
                ForEach(Array(viewModel.weekdayLetters.enumerated()), id: \.offset) { _, letter in
                    Text(letter)
                        .font(Paper.Typeface.body(10, weight: .extraBold, relativeTo: .caption2))
                        .foregroundStyle(Paper.Ink.inkQuiet)
                }
                ForEach(viewModel.monthCells) { cell in
                    MonthDayCell(cell: cell, viewModel: viewModel)
                }
            }
            .padding(.top, 12)

            HStack(spacing: 12) {
                legend(Paper.Ink.columnOff, "Under 5k")
                legend(Paper.Ink.peach, "5k and up")
                legend(Color(paperHex: 0xF7B3C2), "Goal hit")
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 8)

            if !viewModel.hasMonthHistory {
                HStack(alignment: .center, spacing: 10) {
                    PipView(look: .sleepy, size: 40)
                    Text(viewModel.monthEmptyMessage)
                        .font(Paper.Typeface.body(13))
                        .foregroundStyle(Paper.Ink.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .noteBox(fill: Paper.Ink.lavender, border: Paper.Ink.lavenderInk)
                .padding(.top, 14)
            } else {
            StatTriplet(items: [
                (viewModel.monthTotalText, "Steps", Paper.Ink.peach),
                (viewModel.monthAverageText, "Daily avg", Paper.Ink.mint),
                (viewModel.monthGoalsText, "Goals hit", Paper.Ink.butter)
            ])
            .padding(.top, 14)

            if !viewModel.topStories.isEmpty {
                SectionHeader(title: "Top Stories of the Month", label: "Section A")
                    .padding(.top, 16)
                ForEach(Array(viewModel.topStories.enumerated()), id: \.element.id) { index, story in
                    ArchiveDayLink(summary: story.summary, viewModel: viewModel) {
                        HeadlineRow(label: "\(index + 1)",
                                    headline: story.headline,
                                    value: story.summary.date.formatted(.dateTime.month(.abbreviated).day()).uppercased(),
                                    highlight: true,
                                    bigLabel: true,
                                    isLink: true)
                    }
                    .buttonStyle(PressButtonStyle(sound: .rustle))
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Collector's Corner")
                    .font(Paper.Typeface.italicBold(16))
                    .foregroundStyle(Paper.Ink.lavenderInk)
                Text("You have \(viewModel.collectorText) this month. Tap any day to reread it.")
                    .font(Paper.Typeface.body(13))
                    .foregroundStyle(Paper.Ink.ink)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .noteBox(fill: Paper.Ink.lavender, border: Paper.Ink.lavenderInk)
            .padding(.top, 14)
            }
        }
    }

    private func monthArrow(title: String, enabled: Bool, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
        }
        .buttonStyle(TicketButtonStyle(fill: Paper.Ink.card, ink: Paper.Ink.ink, isEnabled: enabled, sound: .rustle))
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    private func legend(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 3)
                .fill(color)
                .overlay(RoundedRectangle(cornerRadius: 3).stroke(Paper.Ink.faded, lineWidth: 1))
                .frame(width: 12, height: 12)
            Text(text)
                .font(Paper.Typeface.body(11, weight: .bold, relativeTo: .caption))
                .foregroundStyle(Paper.Ink.inkSoft)
        }
    }
}

/// One day in the month grid: a tiny newspaper, tinted by how much you walked.
struct MonthDayCell: View {
    let cell: ArchiveViewModel.MonthCell
    let viewModel: ArchiveViewModel

    var body: some View {
        if let dayNumber = cell.dayNumber {
            if let summary = cell.summary, summary.steps > 0 {
                ArchiveDayLink(summary: summary, viewModel: viewModel) {
                    tile(dayNumber: dayNumber)
                }
                .buttonStyle(PressButtonStyle(sound: .rustle))
                .accessibilityLabel("\(summary.date.formatted(.dateTime.month(.wide).day())), \(summary.steps.formatted()) steps")
            } else {
                tile(dayNumber: dayNumber)
                    .opacity(0.45)
                    .accessibilityHidden(true)
            }
        } else {
            Color.clear.frame(height: 48)
        }
    }

    private func tile(dayNumber: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("\(dayNumber)")
                .font(Paper.Typeface.body(11, weight: .extraBold, relativeTo: .caption))
                .foregroundStyle(Paper.Ink.ink)
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 2) {
                Capsule().fill(ink).frame(height: 2)
                Capsule().fill(ink).frame(width: 18, height: 2)
            }
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, minHeight: 48, maxHeight: 48, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 4).fill(fill))
        .overlay(RoundedRectangle(cornerRadius: 4).stroke(cell.isBest ? Paper.Ink.ink : Paper.Ink.faded, lineWidth: cell.isBest ? 2.5 : 1))
    }

    private var fill: Color {
        switch cell.level {
        case .empty: return Paper.Ink.card
        case .low: return Paper.Ink.columnOff
        case .middle: return Paper.Ink.peach
        case .goal: return Color(paperHex: 0xF7B3C2)
        }
    }

    private var ink: Color {
        cell.level == .goal ? Paper.Ink.rose : Paper.Ink.faded
    }
}

// MARK: - Shared pieces

/// A row in a headline list: label, headline, value on the right.
struct HeadlineRow: View {
    let label: String
    let headline: String
    let value: String
    var highlight = false
    var bigLabel = false
    /// Tappable rows end with a "›" so they read as links.
    var isLink = false

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Text(label)
                .font(bigLabel ? Paper.Typeface.headline(22) : Paper.Typeface.body(11, weight: .extraBold, relativeTo: .caption))
                .foregroundStyle(bigLabel ? Paper.Ink.rose : Paper.Ink.inkQuiet)
                .frame(width: bigLabel ? 24 : 36, alignment: .leading)
            Text(headline)
                .font(Paper.Typeface.title(14))
                .foregroundStyle(Paper.Ink.ink)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            Text(value)
                .font(Paper.Typeface.body(12, weight: .extraBold))
                .foregroundStyle(highlight ? Paper.Ink.rose : Paper.Ink.inkQuiet)
            if isLink {
                Text("\u{203A}")
                    .font(Paper.Typeface.italicBold(18))
                    .foregroundStyle(Paper.Ink.inkQuiet)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 9)
        .frame(minHeight: Paper.Space.tapTarget)
        .overlay(alignment: .bottom) { ThinRule() }
        .contentShape(Rectangle())
    }
}

/// Three tinted boxes in a row, like the numbers row on the Front Page.
struct StatTriplet: View {
    let items: [(value: String, label: String, fill: Color)]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                if index > 0 {
                    Rectangle().fill(Paper.Ink.ink).frame(width: 1)
                }
                VStack(spacing: 2) {
                    Text(item.value)
                        .font(Paper.Typeface.headline(22))
                        .foregroundStyle(Paper.Ink.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(item.label.uppercased())
                        .font(Paper.Typeface.body(11, weight: .extraBold, relativeTo: .caption))
                        .tracking(0.8)
                        .foregroundStyle(Paper.Ink.inkQuiet)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(item.fill)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .overlay(alignment: .top) { ThinRule(color: Paper.Ink.ink) }
        .overlay(alignment: .bottom) { ThinRule(color: Paper.Ink.ink) }
        .accessibilityElement(children: .combine)
    }
}

#Preview("Archive") {
    ArchivePreviewHost()
}

private struct ArchivePreviewHost: View {
    init() { FontRegistrar.registerAll() }
    var body: some View {
        ArchiveScreen()
            .environment(AppModel.preview())
    }
}
