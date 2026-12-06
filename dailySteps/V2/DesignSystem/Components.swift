//
//  Components.swift
//  dailySteps v2
//
//  Reusable newspaper pieces: masthead, rules, kickers, section headers,
//  the type-column progress bar, stamps and buttons.
//

import SwiftUI

// MARK: - Masthead

struct Masthead: View {
    var size: CGFloat = 40

    var body: some View {
        Text("The Daily Steps")
            .font(Paper.Typeface.masthead(size))
            .foregroundStyle(Paper.Ink.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Rules

/// Two thin lines, the classic newspaper double rule.
struct DoubleRule: View {
    var color: Color = Paper.Ink.ink

    var body: some View {
        VStack(spacing: 2) {
            Rectangle().fill(color).frame(height: 1)
            Rectangle().fill(color).frame(height: 1)
        }
        .accessibilityHidden(true)
    }
}

struct ThinRule: View {
    var color: Color = Paper.Ink.rule
    var weight: CGFloat = 1

    var body: some View {
        Rectangle().fill(color).frame(height: weight).accessibilityHidden(true)
    }
}

// MARK: - Dateline bar

/// The strip under the masthead: "SATURDAY, DEC. 5 · ISSUE NO. 214 · SUNNY 41°F".
struct DatelineBar: View {
    var leading: String
    var center: String? = nil
    var trailing: String? = nil

    var body: some View {
        VStack(spacing: 5) {
            DoubleRule()
            HStack {
                Text(leading.uppercased())
                Spacer(minLength: 6)
                if let center {
                    Text(center.uppercased()).foregroundStyle(Paper.Ink.rose)
                    Spacer(minLength: 6)
                }
                if let trailing { Text(trailing.uppercased()) }
            }
            .font(Paper.Typeface.body(11, weight: .extraBold, relativeTo: .caption))
            .tracking(0.8)
            .foregroundStyle(Paper.Ink.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            ThinRule(color: Paper.Ink.ink)
        }
    }
}

// MARK: - Kicker

/// Small all-caps label above a headline, optionally on a tinted tag.
struct Kicker: View {
    var text: String
    var color: Color = Paper.Ink.rose
    var background: Color? = nil

    var body: some View {
        Text(text.uppercased())
            .font(Paper.Typeface.body(11, weight: .extraBold, relativeTo: .caption))
            .tracking(1)
            .foregroundStyle(color)
            .padding(.horizontal, background == nil ? 0 : 8)
            .padding(.vertical, background == nil ? 0 : 3)
            .background {
                if let background {
                    RoundedRectangle(cornerRadius: 4).fill(background)
                }
            }
    }
}

// MARK: - Section header

/// "The Funnies ............ SECTION C" with a heavy rule under it.
struct SectionHeader: View {
    var title: String
    var label: String? = nil
    var color: Color = Paper.Ink.ink

    var body: some View {
        VStack(spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(Paper.Typeface.italicBold(19, relativeTo: .title3))
                    .foregroundStyle(color)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if let label {
                    Text(label.uppercased())
                        .font(Paper.Typeface.body(11, weight: .extraBold, relativeTo: .caption))
                        .tracking(0.8)
                        .foregroundStyle(Paper.Ink.inkQuiet)
                }
            }
            ThinRule(color: Paper.Ink.ink, weight: 2)
        }
    }
}

// MARK: - Type-column progress

/// Steps shown as columns of type being set: one column per 1,000 steps of the goal.
/// Full columns are inked, the current one is pink, the rest are blank.
struct TypeColumnsProgress: View {
    var steps: Int
    var goal: Int
    var lineHeight: CGFloat = 3

    private var columnCount: Int { max(1, min(20, Int((Double(goal) / 1000).rounded(.up)))) }

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            ForEach(0..<columnCount, id: \.self) { index in
                column(fill: fill(for: index))
            }
        }
        .animation(.easeOut(duration: 0.25), value: steps)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(steps.formatted()) of \(goal.formatted()) steps")
        .accessibilityValue("\(Int(min(1, Double(steps) / Double(max(goal, 1))) * 100)) percent printed")
    }

    private func fill(for index: Int) -> Double {
        let perColumn = Double(goal) / Double(columnCount)
        return min(1, max(0, (Double(steps) - Double(index) * perColumn) / perColumn))
    }

    private func column(fill: Double) -> some View {
        // Six lines of "type"; the short lines make it read as text, not a bar chart.
        let widths: [CGFloat] = [1, 1, 1, 0.7, 1, 0.5]
        return VStack(alignment: .leading, spacing: 3) {
            ForEach(0..<widths.count, id: \.self) { line in
                GeometryReader { proxy in
                    Rectangle()
                        .fill(color(fill: fill, line: line))
                        .frame(width: proxy.size.width * widths[line])
                }
                .frame(height: lineHeight)
            }
        }
        .padding(.trailing, 5)
        .overlay(alignment: .trailing) {
            Rectangle().fill(Paper.Ink.rule).frame(width: 1)
        }
    }

    private func color(fill: Double, line: Int) -> Color {
        if fill >= 1 { return Paper.Ink.ink }
        let threshold = [0, 0, 0.34, 0.34, 0.67, 0.67][line]
        return fill > threshold ? Paper.Ink.roseSoft : Paper.Ink.columnOff
    }
}

// MARK: - Stamp

/// A rubber stamp that thunks onto the page when it appears.
struct Stamp: View {
    var text: String
    var color: Color = Paper.Ink.rose
    var angle: Double = -4
    var playsSound = true

    @State private var landed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Text(text)
            .font(Paper.Typeface.handCaps(24))
            .foregroundStyle(color)
            .padding(.horizontal, 14)
            .padding(.vertical, 2)
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(color, lineWidth: 2.5))
            .rotationEffect(.degrees(landed ? angle : -12))
            .scaleEffect(landed ? 1 : 2.4)
            .opacity(landed ? 1 : 0)
            .onAppear {
                if reduceMotion {
                    landed = true
                } else {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.55)) { landed = true }
                }
                if playsSound {
                    SoundService.shared.play(.stamp)
                    Haptics.stamp()
                }
            }
    }
}

// MARK: - Buttons

/// Every tappable thing in v2 uses this: a small squish, a sound and a haptic tap.
struct PressButtonStyle: ButtonStyle {
    var sound: SoundService.Effect = .tick

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed {
                    SoundService.shared.play(sound)
                    Haptics.tap()
                }
            }
    }
}

/// The big rose button: "Start the presses", "Send to the newsroom". A full-width ticket.
struct PrimaryPaperButtonStyle: ButtonStyle {
    var sound: SoundService.Effect = .tick
    var fill: Color = Paper.Ink.rose

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Paper.Typeface.italicBold(19))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 54)
            .ticket(fill: fill, pressed: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed {
                    SoundService.shared.play(sound)
                    Haptics.tap()
                }
            }
    }
}

/// The everyday button: a small paper ticket with an ink border and a ledge
/// underneath that flattens when you press it. "Change goal ›", "Edit goal", "‹ Front Page".
struct TicketButtonStyle: ButtonStyle {
    var fill: Color = Paper.Ink.blush
    var ink: Color = Color(paperHex: 0x9E3550)
    var font: Font = Paper.Typeface.italicBold(14)
    var fullWidth = false
    var isEnabled = true
    var sound: SoundService.Effect = .tick

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(font)
            .foregroundStyle(ink)
            .lineLimit(1)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: 38)
            .ticket(fill: fill, pressed: configuration.isPressed && isEnabled)
            .opacity(isEnabled ? 1 : 0.4)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed && isEnabled {
                    SoundService.shared.play(sound)
                    Haptics.tap()
                }
            }
    }
}

/// For buttons that draw their own boxes (presets, rest days, votes): adds the ticket's
/// ledge and press, so every button in the paper behaves the same.
struct RaisedButtonStyle: ButtonStyle {
    var cornerRadius: CGFloat = Paper.Space.corner
    var isCircle = false
    var sound: SoundService.Effect = .tick

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .offset(y: configuration.isPressed ? Ticket.ledge : 0)
            .background {
                Group {
                    if isCircle { Circle().fill(Paper.Ink.ink) }
                    else { RoundedRectangle(cornerRadius: cornerRadius).fill(Paper.Ink.ink) }
                }
                .offset(y: Ticket.ledge)
            }
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed {
                    SoundService.shared.play(sound)
                    Haptics.tap()
                }
            }
    }
}

enum Ticket {
    static let ledge: CGFloat = 2.5
}

extension View {
    /// The ticket look: fill, ink border, and an ink ledge below that the face sinks into when pressed.
    func ticket(fill: Color, pressed: Bool = false, cornerRadius: CGFloat = 8) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius)
        return self
            .background(shape.fill(fill))
            .overlay(shape.stroke(Paper.Ink.ink, lineWidth: 1.5))
            .offset(y: pressed ? Ticket.ledge : 0)
            .background(shape.fill(Paper.Ink.ink).offset(y: Ticket.ledge))
            .animation(.easeOut(duration: 0.08), value: pressed)
    }
}

struct ChipButtonStyle: ButtonStyle {
    var isSelected: Bool
    var sound: SoundService.Effect = .tick

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Paper.Typeface.body(13, weight: .extraBold))
            .foregroundStyle(isSelected ? Color.white : Paper.Ink.ink)
            .frame(minHeight: Paper.Space.tapTarget)
            .padding(.horizontal, 10)
            .ticket(fill: isSelected ? Paper.Ink.ink : Paper.Ink.card, pressed: configuration.isPressed, cornerRadius: Paper.Space.corner)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed {
                    SoundService.shared.play(sound)
                    Haptics.tap()
                }
            }
    }
}

// MARK: - Page background

extension View {
    /// Cream paper background, edge to edge.
    func paperBackground() -> some View {
        background(Paper.Ink.paper.ignoresSafeArea())
    }

    /// A tinted box with a dashed border, used for Pip's notes and the gossip box.
    func noteBox(fill: Color, border: Color) -> some View {
        padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: Paper.Space.corner).fill(fill))
            .overlay(
                RoundedRectangle(cornerRadius: Paper.Space.corner)
                    .stroke(border, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            )
    }
}
