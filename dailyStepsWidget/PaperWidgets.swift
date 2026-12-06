//
//  PaperWidgets.swift
//  dailyStepsWidget
//
//  The v2 newspaper widgets:
//   • Today's Edition: small, medium, and Lock Screen (rectangular, circular, inline)
//   • Gossip Column: small
//
//  They read two things from the App Group:
//   • "currentStepCount" / "stepCountDate", kept current by HealthManager (live steps)
//   • "v2.widget.snapshot", written by the app (headlines, goal, streak)
//

import WidgetKit
import SwiftUI

// MARK: - Shared data (mirror of PaperWidgetSnapshot in the app: keep the same fields)

struct PaperWidgetSnapshot: Codable, Equatable {
    var day: String
    var goal: Int
    var todaySteps: Int
    var earlyProof: String
    var headline: String
    var gossipHeadline: String
    var streak: Int
    var issueNumber: Int
}

struct PaperEntry: TimelineEntry {
    let date: Date
    let steps: Int
    let goal: Int
    let earlyProof: String
    let headline: String
    let gossipHeadline: String
    let streak: Int
    /// False when the app hasn't written today's paper yet.
    let hasTodaysPaper: Bool

    var progress: Double { min(1, Double(steps) / Double(max(goal, 1))) }
    var stepsLeft: Int { max(0, goal - steps) }
    var goalReached: Bool { steps >= goal }

    static let sample = PaperEntry(
        date: Date(), steps: 3_208, goal: 8_000,
        earlyProof: "Saturday Picks Up Speed, Pip Hopeful",
        headline: "Local Walker Logs 9,412 Steps; Dog Requests a Nap",
        gossipHeadline: "Walker Spotted on the Stairs 2 Times!",
        streak: 12, hasTodaysPaper: true
    )
}

private enum PaperData {
    static let defaults = UserDefaults(suiteName: "group.com.andrearamonroy.dailySteps")

    static func currentEntry(at date: Date = Date()) -> PaperEntry {
        let calendar = Calendar.current
        let snapshot = defaults?.data(forKey: "v2.widget.snapshot")
            .flatMap { try? JSONDecoder().decode(PaperWidgetSnapshot.self, from: $0) }
        let isToday = snapshot?.day == dayKey(date)

        // Live steps from HealthManager, if they're from today.
        var steps = 0
        if let stepsDate = defaults?.object(forKey: "stepCountDate") as? Date, calendar.isDateInToday(stepsDate) {
            steps = defaults?.integer(forKey: "currentStepCount") ?? 0
        }
        if isToday, let snapshot { steps = max(steps, snapshot.todaySteps) }

        let savedGoal = defaults?.object(forKey: "stepGoal")
        let fallbackGoal = (savedGoal as? Int) ?? Int((savedGoal as? Double) ?? 10_000)
        let goal = (isToday ? snapshot?.goal : nil) ?? fallbackGoal

        #if DEBUG
        // Testing builds: say so plainly when the widget can't reach the app's shared storage
        // (the App Group isn't in the widget's signing).
        if FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.andrearamonroy.dailySteps") == nil {
            return PaperEntry(date: date, steps: 0, goal: 1, earlyProof: "Widget can't reach the app's data (App Group)",
                              headline: "", gossipHeadline: "Widget can't reach the app's data", streak: 0, hasTodaysPaper: false)
        }
        #endif

        return PaperEntry(
            date: date,
            steps: steps,
            goal: max(goal, 1),
            earlyProof: isToday ? (snapshot?.earlyProof ?? "") : "Story Developing: \(steps.formatted()) Steps and Counting",
            headline: isToday ? (snapshot?.headline ?? "") : "Today's paper is at the printer",
            gossipHeadline: isToday ? (snapshot?.gossipHeadline ?? "") : "Pip is out chasing a story",
            streak: snapshot?.streak ?? 0,
            hasTodaysPaper: isToday
        )
    }

    static func dayKey(_ date: Date) -> String {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}

struct PaperProvider: TimelineProvider {
    func placeholder(in context: Context) -> PaperEntry { .sample }

    func getSnapshot(in context: Context, completion: @escaping (PaperEntry) -> Void) {
        completion(context.isPreview ? .sample : PaperData.currentEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PaperEntry>) -> Void) {
        let now = Date()
        let entry = PaperData.currentEntry(at: now)
        // Redraw every 15 minutes, and right after midnight for the new day.
        let quarterHour = now.addingTimeInterval(15 * 60)
        let midnight = Calendar.current.startOfDay(for: now.addingTimeInterval(24 * 60 * 60))
        completion(Timeline(entries: [entry], policy: .after(min(quarterHour, midnight))))
    }
}

// MARK: - Look

private enum WPaper {
    static let paper = Color(red: 0xFB / 255, green: 0xF3 / 255, blue: 0xE6 / 255)
    static let ink = Color(red: 0x4A / 255, green: 0x33 / 255, blue: 0x28 / 255)
    static let inkSoft = Color(red: 0x6E / 255, green: 0x54 / 255, blue: 0x46 / 255)
    static let rose = Color(red: 0xC2 / 255, green: 0x53 / 255, blue: 0x6B / 255)
    static let roseSoft = Color(red: 0xE9 / 255, green: 0x8A / 255, blue: 0x9F / 255)
    static let columnOff = Color(red: 0xEA / 255, green: 0xDC / 255, blue: 0xCB / 255)
    static let lavenderInk = Color(red: 0x6C / 255, green: 0x4F / 255, blue: 0x95 / 255)
    static let pipBody = Color(red: 0xC9 / 255, green: 0xD3 / 255, blue: 0xE8 / 255)
    static let pipHat = Color(red: 0xE9 / 255, green: 0x8A / 255, blue: 0x9F / 255)
    static let beak = Color(red: 0xF2 / 255, green: 0xB5 / 255, blue: 0x44 / 255)
    static let pipHatBand = Color(red: 0xC2 / 255, green: 0x53 / 255, blue: 0x6B / 255)

    static func masthead(_ size: CGFloat) -> Font { .custom("UnifrakturMaguntia", size: size) }
    static func headline(_ size: CGFloat) -> Font { .custom("DSFraunces-ExtraBold", size: size) }
    static func italic(_ size: CGFloat) -> Font { .custom("DSFraunces-Italic", size: size) }
    static func label(_ size: CGFloat) -> Font { .custom("DSNunito-ExtraBold", size: size) }
    static func hand(_ size: CGFloat) -> Font { .custom("PatrickHandSC-Regular", size: size) }
}

/// Type columns, one per 1,000 steps of the goal (up to 12): inked, in progress, blank.
private struct WidgetColumns: View {
    let steps: Int
    let goal: Int
    var height: CGFloat = 14
    var monochrome = false

    private var count: Int { max(1, min(12, Int((Double(goal) / 1_000).rounded(.up)))) }

    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<count, id: \.self) { index in
                Rectangle()
                    .fill(color(for: index))
                    .frame(height: height)
            }
        }
    }

    private func color(for index: Int) -> Color {
        let perColumn = Double(goal) / Double(count)
        let fill = (Double(steps) - Double(index) * perColumn) / perColumn
        if monochrome {
            return fill >= 1 ? .primary : (fill > 0 ? .primary.opacity(0.55) : .primary.opacity(0.2))
        }
        return fill >= 1 ? WPaper.ink : (fill > 0 ? WPaper.roseSoft : WPaper.columnOff)
    }
}

private struct WidgetDoubleRule: View {
    var color: Color = WPaper.ink
    var body: some View {
        VStack(spacing: 2) {
            Rectangle().fill(color).frame(height: 1)
            Rectangle().fill(color).frame(height: 1)
        }
    }
}

/// Pip in sunglasses, built from simple shapes (widgets can't animate).
/// Pip in his gossip-reporter sunglasses, drawn exactly like the app's PipView
/// (same 60 x 60 shapes, newsboy cap and all), but without animation for widgets.
private struct WidgetPip: View {
    var size: CGFloat = 38

    var body: some View {
        Canvas { context, canvasSize in
            let s = canvasSize.width / 60
            func r(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
                CGRect(x: x * s, y: y * s, width: w * s, height: h * s)
            }
            // Body and head
            context.fill(Path(ellipseIn: r(10, 21, 40, 34)), with: .color(WPaper.pipBody))
            context.fill(Path(ellipseIn: r(17, 9, 26, 26)), with: .color(WPaper.pipBody))
            // Newsboy cap
            var cap = Path()
            cap.move(to: CGPoint(x: 17 * s, y: 16 * s))
            cap.addQuadCurve(to: CGPoint(x: 43 * s, y: 16 * s), control: CGPoint(x: 30 * s, y: 2 * s))
            cap.closeSubpath()
            context.fill(cap, with: .color(WPaper.pipHat))
            context.fill(Path(roundedRect: r(15, 15, 30, 4), cornerRadius: 2 * s), with: .color(WPaper.pipHatBand))
            // Sunglasses
            context.fill(Path(roundedRect: r(20, 20, 9, 6), cornerRadius: 2 * s), with: .color(WPaper.ink))
            context.fill(Path(roundedRect: r(31, 20, 9, 6), cornerRadius: 2 * s), with: .color(WPaper.ink))
            context.fill(Path(r(29, 22, 2, 1.2)), with: .color(WPaper.ink))
            // Beak
            var beak = Path()
            beak.move(to: CGPoint(x: 27 * s, y: 27 * s))
            beak.addLine(to: CGPoint(x: 30 * s, y: 31 * s))
            beak.addLine(to: CGPoint(x: 33 * s, y: 27 * s))
            beak.closeSubpath()
            context.fill(beak, with: .color(WPaper.beak))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - Today's Edition

struct PaperProgressWidget: Widget {
    // Same kind as the v1 widget, so widgets people already placed switch to the paper design.
    let kind = "dailyStepsWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PaperProvider()) { entry in
            PaperProgressView(entry: entry)
        }
        .configurationDisplayName("Today's Edition")
        .description("Watch today's paper being written as you walk.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}

struct PaperProgressView: View {
    let entry: PaperEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .systemMedium: medium
        case .accessoryRectangular: lockRectangular
        case .accessoryCircular: lockCircular
        case .accessoryInline: lockInline
        default: small
        }
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("The Daily Steps")
                .font(WPaper.masthead(17))
                .foregroundStyle(WPaper.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            WidgetDoubleRule().padding(.top, 2)
            Spacer(minLength: 4)
            Text(entry.steps.formatted())
                .font(WPaper.headline(34))
                .foregroundStyle(WPaper.rose)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text("of \(entry.goal.formatted()) steps")
                .font(WPaper.label(12))
                .foregroundStyle(WPaper.inkSoft)
            Spacer(minLength: 4)
            WidgetColumns(steps: entry.steps, goal: entry.goal)
        }
        .containerBackground(WPaper.paper, for: .widget)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("The Daily Steps. \(entry.steps.formatted()) of \(entry.goal.formatted()) steps.")
    }

    private var medium: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 0) {
                Text("The Daily Steps")
                    .font(WPaper.masthead(16))
                    .foregroundStyle(WPaper.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 4)
                Text(entry.steps.formatted())
                    .font(WPaper.headline(30))
                    .foregroundStyle(WPaper.rose)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text("of \(entry.goal.formatted()) \u{00B7} \(Int(entry.progress * 100))% printed")
                    .font(WPaper.label(11))
                    .foregroundStyle(WPaper.inkSoft)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                WidgetColumns(steps: entry.steps, goal: entry.goal, height: 12)
            }
            .frame(width: 128)

            Rectangle().fill(WPaper.columnOff).frame(width: 1)

            VStack(alignment: .leading, spacing: 6) {
                Text(entry.goalReached ? "PRESSES ROLLING" : "EARLY PROOF")
                    .font(WPaper.label(10))
                    .tracking(0.8)
                    .foregroundStyle(WPaper.rose)
                Text(entry.earlyProof)
                    .font(WPaper.headline(18))
                    .foregroundStyle(WPaper.ink)
                    .lineLimit(4)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                Text(entry.goalReached
                     ? "Tomorrow's front page is printing."
                     : "\(entry.stepsLeft.formatted()) steps to tomorrow's front page")
                    .font(WPaper.italic(11))
                    .foregroundStyle(WPaper.inkSoft)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .containerBackground(WPaper.paper, for: .widget)
    }

    private var lockRectangular: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("The Daily Steps")
                .font(WPaper.masthead(14))
                .lineLimit(1)
            Text("\(entry.steps.formatted()) / \(entry.goal.formatted())")
                .font(WPaper.headline(15))
                .widgetAccentable()
            WidgetColumns(steps: entry.steps, goal: entry.goal, height: 6, monochrome: true)
        }
        .containerBackground(.clear, for: .widget)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(entry.steps.formatted()) of \(entry.goal.formatted()) steps")
    }

    private var lockCircular: some View {
        Gauge(value: entry.progress) {
            Text("Steps")
        } currentValueLabel: {
            Text(shortSteps)
                .font(WPaper.headline(14))
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .widgetAccentable()
        .containerBackground(.clear, for: .widget)
    }

    private var lockInline: some View {
        Text("\(entry.steps.formatted()) steps \u{00B7} \(Int(entry.progress * 100))% printed")
            .containerBackground(.clear, for: .widget)
    }

    private var shortSteps: String {
        entry.steps >= 1_000
            ? (Double(entry.steps) / 1_000).formatted(.number.precision(.fractionLength(1))) + "k"
            : entry.steps.formatted()
    }
}

// MARK: - Gossip Column

struct PaperGossipWidget: Widget {
    let kind = "v2.paper.gossip"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PaperProvider()) { entry in
            PaperGossipView(entry: entry)
        }
        .configurationDisplayName("Gossip Column")
        .description("Today's gossip headline from Pip.")
        .supportedFamilies([.systemSmall])
    }
}

struct PaperGossipView: View {
    let entry: PaperEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("GOSSIP \u{00B7} 7 AM")
                .font(WPaper.label(10))
                .tracking(0.8)
                .foregroundStyle(WPaper.lavenderInk)
            Text(entry.gossipHeadline)
                .font(WPaper.hand(21))
                .foregroundStyle(WPaper.ink)
                .lineLimit(4)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 0)
            HStack(alignment: .bottom) {
                Text("Tap to read")
                    .font(WPaper.label(11))
                    .foregroundStyle(WPaper.inkSoft)
                Spacer()
                WidgetPip(size: 44)
            }
        }
        .containerBackground(WPaper.paper, for: .widget)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Gossip column: \(entry.gossipHeadline)")
    }
}

// MARK: - Previews

#Preview("Small", as: .systemSmall) {
    PaperProgressWidget()
} timeline: {
    PaperEntry.sample
}

#Preview("Medium", as: .systemMedium) {
    PaperProgressWidget()
} timeline: {
    PaperEntry.sample
}

#Preview("Lock Screen", as: .accessoryRectangular) {
    PaperProgressWidget()
} timeline: {
    PaperEntry.sample
}

#Preview("Gossip", as: .systemSmall) {
    PaperGossipWidget()
} timeline: {
    PaperEntry.sample
}
