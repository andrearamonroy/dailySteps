//
//  PipView.swift
//  dailySteps v2
//
//  Pip, the staff pigeon, drawn in code so he scales to any size and can blink and bob.
//  Swap this for illustrated artwork later without touching the screens that use it.
//

import SwiftUI

struct PipView: View {
    enum Look {
        case normal        // round eyes, rosy cheeks
        case sunglasses    // gossip reporter
        case sleepy        // closed eyes, for rest days
    }

    var look: Look = .normal
    var size: CGFloat = 60
    var isAnimated = true

    @State private var bobUp = false
    @State private var blink = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Canvas { context, canvasSize in
            // All shapes are drawn in a 60 x 60 space and scaled to fit.
            let s = canvasSize.width / 60
            func r(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
                CGRect(x: x * s, y: y * s, width: w * s, height: h * s)
            }

            // Body and head
            context.fill(Path(ellipseIn: r(10, 21, 40, 34)), with: .color(Paper.Ink.pipBody))
            context.fill(Path(ellipseIn: r(17, 9, 26, 26)), with: .color(Paper.Ink.pipBody))

            // Newsboy cap
            var cap = Path()
            cap.move(to: CGPoint(x: 17 * s, y: 16 * s))
            cap.addQuadCurve(to: CGPoint(x: 43 * s, y: 16 * s), control: CGPoint(x: 30 * s, y: 2 * s))
            cap.closeSubpath()
            context.fill(cap, with: .color(Paper.Ink.pipHat))
            context.fill(Path(roundedRect: r(15, 15, 30, 4), cornerRadius: 2 * s), with: .color(Paper.Ink.pipHatBand))

            // Eyes
            switch look {
            case .normal:
                let eyeHeight: CGFloat = blink ? 0.6 : 4.4
                context.fill(Path(ellipseIn: r(22.8, 23 - eyeHeight / 2, 4.4, eyeHeight)), with: .color(Paper.Ink.ink))
                context.fill(Path(ellipseIn: r(32.8, 23 - eyeHeight / 2, 4.4, eyeHeight)), with: .color(Paper.Ink.ink))
            case .sunglasses:
                context.fill(Path(roundedRect: r(20, 20, 9, 6), cornerRadius: 2 * s), with: .color(Paper.Ink.ink))
                context.fill(Path(roundedRect: r(31, 20, 9, 6), cornerRadius: 2 * s), with: .color(Paper.Ink.ink))
                context.fill(Path(r(29, 22, 2, 1.2)), with: .color(Paper.Ink.ink))
            case .sleepy:
                var lids = Path()
                lids.move(to: CGPoint(x: 22.5 * s, y: 23 * s))
                lids.addQuadCurve(to: CGPoint(x: 27.5 * s, y: 23 * s), control: CGPoint(x: 25 * s, y: 25.5 * s))
                lids.move(to: CGPoint(x: 32.5 * s, y: 23 * s))
                lids.addQuadCurve(to: CGPoint(x: 37.5 * s, y: 23 * s), control: CGPoint(x: 35 * s, y: 25.5 * s))
                context.stroke(lids, with: .color(Paper.Ink.ink), lineWidth: 1.6 * s)
            }

            // Cheeks
            if look != .sunglasses {
                context.fill(Path(ellipseIn: r(18, 26, 6, 4)), with: .color(Paper.Ink.cheek))
                context.fill(Path(ellipseIn: r(36, 26, 6, 4)), with: .color(Paper.Ink.cheek))
            }

            // Beak
            var beak = Path()
            beak.move(to: CGPoint(x: 27 * s, y: 27 * s))
            beak.addLine(to: CGPoint(x: 30 * s, y: 31 * s))
            beak.addLine(to: CGPoint(x: 33 * s, y: 27 * s))
            beak.closeSubpath()
            context.fill(beak, with: .color(Paper.Ink.beak))
        }
        .frame(width: size, height: size)
        .offset(y: bobUp ? -size * 0.05 : 0)
        .accessibilityHidden(true)
        .onAppear(perform: startAnimating)
        .task(id: isAnimated) { await blinkLoop() }
    }

    private func startAnimating() {
        guard isAnimated, !reduceMotion else { return }
        withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
            bobUp = true
        }
    }

    /// Blinks every few seconds while the view is on screen.
    private func blinkLoop() async {
        guard isAnimated, !reduceMotion, look == .normal else { return }
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(Double.random(in: 3.0...5.0)))
            blink = true
            try? await Task.sleep(for: .milliseconds(140))
            blink = false
        }
    }
}

#Preview("Pip") {
    HStack(spacing: 24) {
        PipView(look: .normal, size: 80)
        PipView(look: .sunglasses, size: 80)
        PipView(look: .sleepy, size: 80)
    }
    .padding()
    .paperBackground()
}
