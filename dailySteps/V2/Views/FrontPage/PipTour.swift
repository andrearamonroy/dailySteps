//
//  PipTour.swift
//  dailySteps v2
//
//  Pip's tips: a short guided tour of the Front Page the first time someone opens the paper.
//  Each stop dims the page, cuts a spotlight around the thing Pip is talking about, and
//  shows Pip with one line of advice. Shown once; "Replay Pip's tips" on the Me page brings it back.
//

import SwiftUI

enum PipTourStop: Int, CaseIterable, Hashable {
    case hello, today, goal, funnies, gossip, archiveTab, meTab

    var title: String {
        switch self {
        case .hello: return "Hi, I'm Pip!"
        case .today: return "Today's Edition"
        case .goal: return "Your goal"
        case .funnies: return "The Funnies"
        case .gossip: return "The Gossip Column"
        case .archiveTab: return "The Archive"
        case .meTab: return "Your Press Pass"
        }
    }

    var tip: String {
        switch self {
        case .hello:
            return "Staff pigeon, gossip reporter and comic star. Let me show you around your paper."
        case .today:
            return "Every 1,000 steps sets a column of type. Fill them all and tomorrow's paper goes to print."
        case .goal:
            return "Want a different goal? Tap here. I log every change, up or down."
        case .funnies:
            return "A new comic every morning, starring yours truly."
        case .gossip:
            return "Fresh gossip daily. Tap the card for the full scoop and to vote in the Rumor Mill."
        case .archiveTab:
            return "Every paper you earn is saved in the Archive. Tap any day to reread it."
        case .meTab:
            return "Your goal, rest days and goal history live here. That's the tour. Now go make headlines!"
        }
    }

    /// Stops on the tab bar, which sits outside the Front Page: Pip points down at them.
    var isTab: Bool { self == .archiveTab || self == .meTab }

    /// Stops with nothing to spotlight (Pip's hello): the note sits in the middle of the page.
    var isCentered: Bool { self == .hello }

    /// Where the tab sits across the bar (3 tabs: Front Page, Archive, Me).
    var tabCenterFraction: CGFloat { self == .archiveTab ? 0.5 : 5.0 / 6.0 }
}

enum PipTourStorage {
    static let doneKey = "v2.pipTour.done"
}

struct PipTourAnchorKey: PreferenceKey {
    static var defaultValue: [PipTourStop: Anchor<CGRect>] = [:]
    static func reduce(value: inout [PipTourStop: Anchor<CGRect>], nextValue: () -> [PipTourStop: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

extension View {
    /// Marks a view as a stop on Pip's tour, so the tour can scroll to it and spotlight it.
    func pipTourStop(_ stop: PipTourStop) -> some View {
        self
            .id(stop)
            .anchorPreference(key: PipTourAnchorKey.self, value: .bounds) { [stop: $0] }
    }
}

/// Runs the tour over the Front Page's scroll view.
struct PipTourOverlay: View {
    let anchors: [PipTourStop: Anchor<CGRect>]
    let proxy: ScrollViewProxy
    @Binding var isRunning: Bool

    @State private var index = 0
    @AppStorage(PipTourStorage.doneKey) private var isDone = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The stops that exist on this paper (a brand-new reader may not have a comic yet).
    private var stops: [PipTourStop] {
        PipTourStop.allCases.filter { $0.isTab || $0.isCentered || anchors[$0] != nil }
    }

    var body: some View {
        GeometryReader { geo in
            if isRunning, index < stops.count {
                let stop = stops[index]
                let spot: CGRect? = anchors[stop].map { geo[$0].insetBy(dx: -8, dy: -8) }
                ZStack(alignment: .topLeading) {
                    Dimmer(spotlight: spot, size: geo.size)
                        .onTapGesture { advance() }
                    bubble(for: stop, spot: spot, in: geo.size)
                }
                .transition(.opacity)
                .onAppear { scroll(to: stop) }
                .onChange(of: index) { _, _ in
                    if index < stops.count { scroll(to: stops[index]) }
                }
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: index)
        .animation(.easeInOut(duration: 0.25), value: isRunning)
    }

    // MARK: Bubble

    private func bubble(for stop: PipTourStop, spot: CGRect?, in size: CGSize) -> some View {
        let width: CGFloat = min(size.width - 32, 340)
        let isLast = index == stops.count - 1
        let card = VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                VStack(spacing: 4) {
                    PipView(size: stop.isCentered ? 64 : 46)
                    if stop.isCentered { PipNameTag() }
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("PIP'S TIP \(index + 1) OF \(stops.count)")
                        .font(Paper.Typeface.body(10, weight: .extraBold, relativeTo: .caption2))
                        .tracking(0.8)
                        .foregroundStyle(Paper.Ink.inkQuiet)
                    Text(stop.title)
                        .font(Paper.Typeface.italicBold(17))
                        .foregroundStyle(Paper.Ink.ink)
                    Text(stop.tip)
                        .font(Paper.Typeface.body(13))
                        .foregroundStyle(Paper.Ink.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            HStack {
                if !isLast {
                    Button("Skip tour") { finish() }
                        .buttonStyle(TicketButtonStyle(fill: Paper.Ink.card, ink: Paper.Ink.inkQuiet, font: Paper.Typeface.body(12, weight: .extraBold)))
                }
                Spacer()
                Button(isLast ? "Got it \u{203A}" : "Next \u{203A}") { advance() }
                    .buttonStyle(TicketButtonStyle(sound: isLast ? .stamp : .rustle))
            }
        }
        .padding(14)
        .frame(width: width)
        .background(RoundedRectangle(cornerRadius: 12).fill(Paper.Ink.butter))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Paper.Ink.ink, lineWidth: 1.5))
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)

        let x = (size.width - width) / 2
        // Below the spotlight when it's in the top half, above it otherwise; tab stops sit at the bottom.
        let estimatedHeight: CGFloat = 170
        let y: CGFloat
        if stop.isCentered {
            y = (size.height - estimatedHeight) / 2 - 20
        } else if let spot, !stop.isTab {
            y = spot.midY < size.height / 2
                ? min(spot.maxY + 14, size.height - estimatedHeight - 12)
                : max(spot.minY - estimatedHeight - 14, 12)
        } else {
            y = size.height - estimatedHeight - 28
        }

        return ZStack(alignment: .topLeading) {
            card.offset(x: x, y: y)
            if stop.isTab {
                // A little arrow pointing down at the tab.
                Image(systemName: "arrowtriangle.down.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(Paper.Ink.butter)
                    .overlay(Image(systemName: "arrowtriangle.down").font(.system(size: 22)).foregroundStyle(Paper.Ink.ink))
                    .position(x: size.width * stop.tabCenterFraction, y: size.height - 14)
                    .accessibilityHidden(true)
            }
        }
    }

    // MARK: Steps

    private func scroll(to stop: PipTourStop) {
        guard !stop.isTab, !stop.isCentered else { return }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.35)) {
            proxy.scrollTo(stop, anchor: .center)
        }
    }

    private func advance() {
        if index + 1 < stops.count {
            index += 1
        } else {
            finish()
        }
    }

    private func finish() {
        isDone = true
        isRunning = false
        index = 0
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.35)) {
            proxy.scrollTo(PipTourStop.today, anchor: .top)
        }
    }
}

/// The dark wash over the page, with a rounded hole for the spotlight.
private struct Dimmer: View {
    let spotlight: CGRect?
    let size: CGSize

    var body: some View {
        Path { path in
            path.addRect(CGRect(origin: .zero, size: size))
            if let spotlight {
                path.addRoundedRect(in: spotlight, cornerSize: CGSize(width: 12, height: 12))
            }
        }
        .fill(Color.black.opacity(0.5), style: FillStyle(eoFill: true))
        .overlay {
            if let spotlight {
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Paper.Ink.butter, lineWidth: 2.5)
                    .frame(width: spotlight.width, height: spotlight.height)
                    .position(x: spotlight.midX, y: spotlight.midY)
                    .allowsHitTesting(false)
            }
        }
        .contentShape(Rectangle())
        .accessibilityHidden(true)
    }
}
