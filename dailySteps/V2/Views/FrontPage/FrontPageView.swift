//
//  FrontPageView.swift
//  dailySteps v2
//
//  The Front Page: masthead, Today's Edition (live), yesterday's story, the numbers,
//  the Funnies, Sports and Streak, and the gossip teaser.
//

import SwiftUI
import StoreKit

/// The Front Page tab: pages turn with a page curl (see BookStack).
struct FrontPageScreen: View {
    var body: some View {
        BookStack { FrontPageHome() }
    }
}

/// Builds the view model from the app's data and shows the page.
struct FrontPageHome: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @State private var viewModel: FrontPageViewModel?

    var body: some View {
        Group {
            if let viewModel {
                FrontPageView(viewModel: viewModel)
            } else {
                Paper.Ink.paper.ignoresSafeArea()
            }
        }
        .task {
            if viewModel == nil {
                let created = FrontPageViewModel(model: model)
                viewModel = created
                await created.load()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            // A new day may have started while the app was in the background.
            if phase == .active, let viewModel {
                Task { await viewModel.load() }
            }
        }
    }
}

struct FrontPageView: View {
    let viewModel: FrontPageViewModel

    @State private var tourRunning = false
    @AppStorage(PipTourStorage.doneKey) private var tourDone = false

    var body: some View {
        ScrollViewReader { proxy in
            page
                .overlayPreferenceValue(PipTourAnchorKey.self) { anchors in
                    PipTourOverlay(anchors: anchors, proxy: proxy, isRunning: $tourRunning)
                }
        }
        .task { await startTourIfNeeded() }
        .onChange(of: tourDone) { _, done in
            if !done { Task { await startTourIfNeeded() } }
        }
    }

    /// First visit (or after "Replay Pip's tips"): wait for the paper to land, then start.
    private func startTourIfNeeded() async {
        guard !tourDone, !tourRunning else { return }
        try? await Task.sleep(for: .seconds(1.4))
        while viewModel.isLoading { try? await Task.sleep(for: .milliseconds(200)) }
        // If the Health permission sheet is up, wait for it to close before Pip starts talking.
        await AppActivity.waitUntilActive()
        try? await Task.sleep(for: .milliseconds(600))
        guard !tourDone else { return }
        tourRunning = true
    }

    private var page: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                TodayEditionBox(viewModel: viewModel)
                    .pipTourStop(.today)
                    .padding(.top, 14)
                if let edition = viewModel.edition {
                    YesterdayStory(edition: edition, kicker: viewModel.storyKicker)
                        .padding(.top, 18)
                    NumbersRow(steps: edition.steps, miles: viewModel.milesText, streak: edition.streak)
                        .padding(.top, 16)
                    if !edition.comic.isEmpty || edition.comicStrip != nil {
                        FunniesStrip(panels: edition.comic, strip: edition.comicStrip)
                            .pipTourStop(.funnies)
                            .padding(.top, 18)
                    }
                    SportsAndStreak(viewModel: viewModel)
                        .padding(.top, 18)
                    GossipTeaser(edition: edition)
                        .pipTourStop(.gossip)
                        .padding(.top, 18)
                } else if !viewModel.isLoading {
                    Text("Tomorrow is your first full edition. Keep walking!")
                        .font(Paper.Typeface.italic(15))
                        .foregroundStyle(Paper.Ink.inkSoft)
                        .padding(.top, 18)
                    // New readers still get today's Funnies and Gossip from the Newsroom.
                    if let paper = viewModel.newsroomOnlyEdition {
                        if let strip = paper.comicStrip {
                            FunniesStrip(panels: [], strip: strip)
                                .pipTourStop(.funnies)
                                .padding(.top, 18)
                        }
                        if !paper.gossip.headline.isEmpty {
                            GossipTeaser(edition: paper)
                                .pipTourStop(.gossip)
                                .padding(.top, 18)
                        }
                    }
                }
            }
            .padding(.horizontal, Paper.Space.pageSide)
            .padding(.top, 14)
            .padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
        .paperBackground()
    }

    private var header: some View {
        VStack(spacing: 6) {
            HStack {
                Text("\u{201C}ALL THE STEPS FIT TO PRINT\u{201D}")
                Spacer()
            }
            .font(Paper.Typeface.body(11, weight: .extraBold, relativeTo: .caption))
            .tracking(1)
            .foregroundStyle(Paper.Ink.inkQuiet)
            .accessibilityHidden(true)

            Masthead(size: 44)

            DatelineBar(leading: viewModel.datelineDate,
                        center: viewModel.issueLabel,
                        trailing: viewModel.streakLabel)
        }
    }
}

// MARK: - Today's Edition

struct TodayEditionBox: View {
    let viewModel: FrontPageViewModel
    @Environment(\.book) private var book
    @State private var shownSteps = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.requestReview) private var requestReview

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            DoubleRule()
            HStack(alignment: .firstTextBaseline) {
                Kicker(text: viewModel.goalReachedToday ? "Presses Rolling · Today's Edition" : "Stop the Presses · Today's Edition")
                Spacer()
                Text("GOAL \(viewModel.goal.formatted())")
                    .font(Paper.Typeface.body(11, weight: .extraBold, relativeTo: .caption))
                    .tracking(0.8)
                    .foregroundStyle(Paper.Ink.inkQuiet)
            }

            (Text("Now Printing: ")
             + Text(shownSteps.formatted()).foregroundStyle(Paper.Ink.rose)
             + Text(" Steps and Counting"))
                .font(Paper.Typeface.headline(24))
                .foregroundStyle(Paper.Ink.ink)
                .contentTransition(.numericText(value: Double(shownSteps)))

            TypeColumnsProgress(steps: shownSteps, goal: viewModel.goal)
                .padding(.vertical, 4)

            Text(viewModel.printingNote)
                .font(Paper.Typeface.body(12))
                .foregroundStyle(Paper.Ink.inkSoft)
                .fixedSize(horizontal: false, vertical: true)

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("EARLY PROOF:")
                    .font(Paper.Typeface.body(11, weight: .extraBold, relativeTo: .caption))
                    .tracking(0.8)
                    .foregroundStyle(Paper.Ink.inkQuiet)
                TypewriterText(text: "\u{201C}\(viewModel.earlyProof)\u{201D}")
                    .font(Paper.Typeface.italic(14))
                    .foregroundStyle(Paper.Ink.ink)
            }

            HStack {
                Spacer()
                Button {
                    book?.push { GoalView(backTitle: "Front Page") }
                } label: {
                    Text("Change goal \u{203A}")
                }
                .buttonStyle(TicketButtonStyle(sound: .rustle))
                .accessibilityLabel("Change your step goal")
                .pipTourStop(.goal)
            }
            DoubleRule()
        }
        .onAppear { animateSteps(to: viewModel.todaySteps, fromZero: true) }
        .onChange(of: viewModel.todaySteps) { _, newValue in
            animateSteps(to: newValue, fromZero: false)
            viewModel.publishWidgetSnapshot()
            askForRatingIfGoalReached(steps: newValue)
        }
        .accessibilityElement(children: .contain)
    }

    /// A happy moment: today's goal just printed. Maybe ask for an App Store rating.
    private func askForRatingIfGoalReached(steps: Int) {
        guard viewModel.goal > 0, steps >= viewModel.goal, ReviewPrompter.goalReachedToday() else { return }
        Task {
            try? await Task.sleep(for: .seconds(2))   // let the celebration land first
            requestReview()
        }
    }

    private func animateSteps(to value: Int, fromZero: Bool) {
        if reduceMotion {
            shownSteps = value
            return
        }
        if fromZero { shownSteps = 0 }
        withAnimation(.easeOut(duration: fromZero ? 1.4 : 0.4)) {
            shownSteps = value
        }
    }
}

// MARK: - Yesterday's story

struct YesterdayStory: View {
    let edition: Edition
    let kicker: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Kicker(text: kicker, color: Color(paperHex: 0x9E3550), background: Paper.Ink.blush)

            Text(Headline.highlighted(edition.headline))
                .font(Paper.Typeface.headline(30))
                .foregroundStyle(Paper.Ink.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            if !edition.deck.isEmpty {
                Text(edition.deck)
                    .font(Paper.Typeface.italic(15))
                    .foregroundStyle(Paper.Ink.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text("BY PIP, STAFF PIGEON")
                .font(Paper.Typeface.body(11, weight: .extraBold, relativeTo: .caption))
                .tracking(0.8)
                .foregroundStyle(Paper.Ink.inkQuiet)
            ThinRule()

            if edition.story.count >= 2 {
                HStack(alignment: .top, spacing: 14) {
                    DropCapParagraph(text: edition.story[0])
                    Rectangle().fill(Paper.Ink.rule).frame(width: 1)
                    Text(edition.story[1])
                        .font(Paper.Typeface.body(13))
                        .foregroundStyle(Paper.Ink.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else if let only = edition.story.first {
                DropCapParagraph(text: only)
            }
        }
    }
}

/// A paragraph whose first letter is a big rose initial.
struct DropCapParagraph: View {
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 4) {
            Text(String(text.prefix(1)))
                .font(Paper.Typeface.headline(40))
                .foregroundStyle(Paper.Ink.rose)
                .padding(.top, -4)
                .accessibilityHidden(true)
            Text(String(text.dropFirst()))
                .font(Paper.Typeface.body(13))
                .foregroundStyle(Paper.Ink.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(text)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Numbers row

struct NumbersRow: View {
    let steps: Int
    let miles: String
    let streak: Int

    var body: some View {
        HStack(spacing: 0) {
            cell(value: steps.formatted(), label: "Steps", fill: Paper.Ink.peach)
            Rectangle().fill(Paper.Ink.ink).frame(width: 1)
            cell(value: miles, label: "Miles", fill: Paper.Ink.mint)
            Rectangle().fill(Paper.Ink.ink).frame(width: 1)
            cell(value: streak.formatted(), label: "Day Streak", fill: Paper.Ink.butter)
        }
        .fixedSize(horizontal: false, vertical: true)
        .overlay(alignment: .top) { ThinRule(color: Paper.Ink.ink) }
        .overlay(alignment: .bottom) { ThinRule(color: Paper.Ink.ink) }
        .accessibilityElement(children: .combine)
    }

    private func cell(value: String, label: String, fill: Color) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(Paper.Typeface.headline(24))
                .foregroundStyle(Paper.Ink.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label.uppercased())
                .font(Paper.Typeface.body(11, weight: .extraBold, relativeTo: .caption))
                .tracking(0.8)
                .foregroundStyle(Paper.Ink.inkQuiet)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(fill)
    }
}

// MARK: - Sports and streak

struct SportsAndStreak: View {
    let viewModel: FrontPageViewModel

    var body: some View {
        VStack(spacing: 10) {
            ThinRule(color: Paper.Ink.ink, weight: 2)
            HStack(alignment: .top, spacing: 14) {
                column(kicker: "Sports", color: Paper.Ink.mintInk,
                       headline: viewModel.sportsHeadline, note: viewModel.sportsNote)
                Rectangle().fill(Paper.Ink.rule).frame(width: 1)
                column(kicker: "Streak Report", color: Paper.Ink.lavenderInk,
                       headline: viewModel.streakHeadline, note: viewModel.streakNote)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func column(kicker: String, color: Color, headline: String, note: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Kicker(text: kicker, color: color)
            Text(headline)
                .font(Paper.Typeface.title(17))
                .foregroundStyle(Paper.Ink.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(note)
                .font(Paper.Typeface.body(12))
                .foregroundStyle(Paper.Ink.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Gossip teaser

struct GossipTeaser: View {
    let edition: Edition
    @Environment(\.book) private var book

    private var gossip: GossipItem { edition.gossip }

    var body: some View {
        Button {
            book?.push { GossipView(edition: edition) }
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text("The Gossip Column")
                        .font(Paper.Typeface.italicBold(18))
                        .foregroundStyle(Paper.Ink.lavenderInk)
                    Spacer()
                    Text("SECTION D")
                        .font(Paper.Typeface.body(11, weight: .extraBold, relativeTo: .caption))
                        .tracking(0.8)
                        .foregroundStyle(Paper.Ink.inkQuiet)
                }
                HStack(alignment: .center, spacing: 14) {
                    Text(gossip.headline)
                        .font(Paper.Typeface.handCaps(30))
                        .foregroundStyle(Paper.Ink.ink)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                    if let photo = edition.gossipImageURL {
                        RemoteImage(url: photo, position: UnitPoint(x: edition.gossipImagePosX, y: edition.gossipImagePosY)) {
                            PipView(look: .sunglasses, size: 86)
                        }
                            .frame(width: 92, height: 92)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Paper.Ink.ink, lineWidth: 1.5))
                    } else {
                        PipView(look: .sunglasses, size: 86)
                    }
                }
                HStack {
                    Text("Read the gossip")
                    Spacer()
                    Text("\u{203A}")
                }
                .font(Paper.Typeface.italicBold(15))
                .foregroundStyle(Paper.Ink.lavenderInk)
                .padding(.horizontal, 12)
                .frame(minHeight: 38)
                .ticket(fill: Paper.Ink.lavender)
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 10).fill(Paper.Ink.card))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Paper.Ink.ink, lineWidth: 1.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(RaisedButtonStyle(cornerRadius: 10, sound: .rustle))
        .accessibilityLabel("Gossip column: \(gossip.headline). Read the full story.")
    }
}

// MARK: - Helpers

enum Headline {
    /// Colors every number in a headline rose, like "Local Walker Logs **9,412** Steps".
    static func highlighted(_ text: String) -> AttributedString {
        var result = AttributedString()
        var buffer = ""
        var bufferIsNumber = false

        func flush() {
            guard !buffer.isEmpty else { return }
            var piece = AttributedString(buffer)
            if bufferIsNumber { piece.foregroundColor = Paper.Ink.rose }
            result += piece
            buffer = ""
        }

        let characters = Array(text)
        for (index, character) in characters.enumerated() {
            // A comma or period counts as part of a number only between two digits.
            let isSeparator: Bool = character == "," || character == "."
            let nextIsDigit: Bool = index + 1 < characters.count && characters[index + 1].isNumber
            let isSeparatorInNumber: Bool = isSeparator && bufferIsNumber && nextIsDigit
            let isNumberCharacter: Bool = character.isNumber || isSeparatorInNumber
            if isNumberCharacter != bufferIsNumber { flush() }
            bufferIsNumber = isNumberCharacter
            buffer.append(character)
        }
        flush()
        return result
    }
}

/// Types its text out letter by letter whenever the text changes, with a rose cursor.
struct TypewriterText: View {
    let text: String
    @State private var visibleCount = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        (Text(String(text.prefix(visibleCount)))
         + Text(visibleCount < text.count ? "\u{258F}" : "").foregroundStyle(Paper.Ink.rose))
            .accessibilityLabel(text)
            .task(id: text) {
                if reduceMotion {
                    visibleCount = text.count
                    return
                }
                visibleCount = 0
                try? await Task.sleep(for: .milliseconds(900))
                while visibleCount < text.count, !Task.isCancelled {
                    visibleCount += 1
                    try? await Task.sleep(for: .milliseconds(45))
                }
            }
    }
}

#Preview("Front Page") {
    V2RootView()
}
