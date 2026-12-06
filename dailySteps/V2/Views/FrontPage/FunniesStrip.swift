//
//  FunniesStrip.swift
//  dailySteps v2
//
//  The three-panel comic. The art is drawn once per scene; only the captions
//  change per person, filled in by the Edition Engine.
//  Swap SceneArt for illustrated images later without touching the rest.
//

import SwiftUI

struct FunniesStrip: View {
    let panels: [ComicPanel]
    /// Today's strip from the Newsroom. When set, it runs instead of Pip's built-in panels.
    var strip: ComicStrip? = nil

    private let tints = [Paper.Ink.sky, Paper.Ink.mint, Paper.Ink.blush]

    var body: some View {
        if let strip {
            NewsroomStrip(strip: strip, fallback: builtIn)
        } else {
            builtIn
        }
    }

    private var builtIn: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "The Funnies", label: "Starring Pip")
            HStack(spacing: 6) {
                ForEach(panels) { panel in
                    ComicPanelView(panel: panel, tint: tints[panel.id % tints.count])
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Comic strip. " + panels.map(\.caption).joined(separator: " "))
    }
}

/// A comic you drew, uploaded in the Newsroom: title, the strip, and a caption.
struct NewsroomStrip<Fallback: View>: View {
    let strip: ComicStrip
    let fallback: Fallback

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: strip.title.isEmpty ? "The Funnies" : strip.title, label: "Starring Pip")
            RemoteImage(url: strip.imageURL, contentMode: .fit) {
                ZStack {
                    RoundedRectangle(cornerRadius: 6).fill(Paper.Ink.sky)
                    ProgressView().tint(Paper.Ink.inkQuiet)
                }
                .frame(height: 176)
            }
            .frame(maxWidth: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Paper.Ink.ink, lineWidth: 1.5))
            if !strip.caption.isEmpty {
                Text(strip.caption)
                    .font(Paper.Typeface.hand(17))
                    .foregroundStyle(Paper.Ink.inkSoft)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Comic strip. \(strip.title). \(strip.caption)")
    }
}

struct ComicPanelView: View {
    let panel: ComicPanel
    let tint: Color

    var body: some View {
        VStack(spacing: 4) {
            Text(panel.caption)
                .font(Paper.Typeface.body(11, weight: .bold, relativeTo: .caption))
                .foregroundStyle(Paper.Ink.ink)
                .lineLimit(4)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 6)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 10).fill(Paper.Ink.card))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Paper.Ink.ink, lineWidth: 1))
            Spacer(minLength: 0)
            SceneArt(scene: panel.scene)
                .frame(height: 78)
        }
        .padding(7)
        .frame(maxWidth: .infinity)
        .frame(height: 176)
        .background(RoundedRectangle(cornerRadius: 6).fill(tint))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Paper.Ink.ink, lineWidth: 1.5))
    }
}

/// A prop drawn in a 100 x 76 space, with Pip placed on top.
struct SceneArt: View {
    let scene: ComicScene

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            ZStack(alignment: .topLeading) {
                Canvas { context, size in
                    draw(scene, in: &context, size: size)
                }
                PipView(look: pip.look, size: w * pip.size, isAnimated: pip.look != .sleepy)
                    .rotationEffect(.degrees(pip.tilt))
                    .position(x: w * pip.x, y: h * pip.y)
            }
        }
        .accessibilityHidden(true)
    }

    private var pip: (x: CGFloat, y: CGFloat, size: CGFloat, look: PipView.Look, tilt: Double) {
        switch scene {
        case .shoes:   return (0.42, 0.55, 0.50, .normal, 0)
        case .hill:    return (0.45, 0.38, 0.38, .normal, -8)
        case .couch:   return (0.42, 0.42, 0.42, .sleepy, -70)
        case .rain:    return (0.38, 0.62, 0.46, .normal, 0)
        case .stairs:  return (0.70, 0.30, 0.34, .normal, 0)
        case .fridge:  return (0.32, 0.60, 0.44, .normal, 6)
        case .sunrise: return (0.50, 0.62, 0.42, .normal, 0)
        case .trophy:  return (0.32, 0.60, 0.44, .normal, -4)
        case .bed:     return (0.30, 0.48, 0.36, .sleepy, -80)
        }
    }

    private func draw(_ scene: ComicScene, in context: inout GraphicsContext, size: CGSize) {
        let sx = size.width / 100, sy = size.height / 76
        func r(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
            CGRect(x: x * sx, y: y * sy, width: w * sx, height: h * sy)
        }
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * sx, y: y * sy) }

        let ground = Color(paperHex: 0xD3DCEF)
        let green = Color(paperHex: 0xB8E0CC)
        let leaf = Color(paperHex: 0x8CCBA9)
        let wood = Color(paperHex: 0xB98B6E)
        let gold = Color(paperHex: 0xF2B544)
        let goldDark = Color(paperHex: 0xE9A42F)
        let rainBlue = Color(paperHex: 0x7F8FA8)

        switch scene {
        case .shoes:
            context.fill(Path(ellipseIn: r(14, 68, 72, 7)), with: .color(ground))
            context.fill(Path(roundedRect: r(70, 58, 22, 11), cornerRadius: 5 * sx), with: .color(Paper.Ink.roseSoft))
            context.fill(Path(ellipseIn: r(72, 54, 12, 8)), with: .color(.white))
        case .hill:
            var hill = Path()
            hill.move(to: p(0, 76)); hill.addQuadLine(to: p(100, 76), control: p(50, 22)); hill.closeSubpath()
            context.fill(hill, with: .color(green))
            context.fill(Path(r(82, 38, 4, 20)), with: .color(wood))
            context.fill(Path(ellipseIn: r(74, 22, 20, 20)), with: .color(leaf))
            var lines = Path()
            lines.move(to: p(8, 30)); lines.addLine(to: p(22, 30))
            lines.move(to: p(4, 40)); lines.addLine(to: p(20, 40))
            context.stroke(lines, with: .color(Color(paperHex: 0x7FB89A)), lineWidth: 1.6)
        case .couch:
            context.fill(Path(roundedRect: r(6, 44, 88, 24), cornerRadius: 12 * sx), with: .color(gold))
            context.fill(Path(roundedRect: r(2, 34, 16, 34), cornerRadius: 8 * sx), with: .color(goldDark))
            context.fill(Path(roundedRect: r(82, 34, 16, 34), cornerRadius: 8 * sx), with: .color(goldDark))
            context.draw(Text("z z z").font(Paper.Typeface.title(9)).foregroundStyle(Paper.Ink.lavenderInk), at: p(74, 14))
        case .rain:
            context.fill(Path(ellipseIn: r(54, 4, 26, 16)), with: .color(Color(paperHex: 0xB9C2D0)))
            context.fill(Path(ellipseIn: r(66, 0, 28, 20)), with: .color(Color(paperHex: 0xB9C2D0)))
            var drops = Path()
            for (x, y) in [(60.0, 26.0), (70.0, 30.0), (80.0, 24.0), (88.0, 32.0), (74.0, 42.0)] {
                drops.move(to: p(CGFloat(x), CGFloat(y))); drops.addLine(to: p(CGFloat(x) - 3, CGFloat(y) + 8))
            }
            context.stroke(drops, with: .color(rainBlue), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
            context.fill(Path(ellipseIn: r(14, 70, 60, 6)), with: .color(ground))
        case .stairs:
            var steps = Path()
            steps.move(to: p(30, 76)); steps.addLine(to: p(30, 64)); steps.addLine(to: p(46, 64))
            steps.addLine(to: p(46, 52)); steps.addLine(to: p(62, 52)); steps.addLine(to: p(62, 40))
            steps.addLine(to: p(78, 40)); steps.addLine(to: p(78, 28)); steps.addLine(to: p(100, 28))
            steps.addLine(to: p(100, 76)); steps.closeSubpath()
            context.fill(steps, with: .color(Color(paperHex: 0xF3D9C4)))
            context.stroke(steps, with: .color(Paper.Ink.ink), lineWidth: 1)
        case .fridge:
            context.fill(Path(roundedRect: r(62, 8, 30, 66), cornerRadius: 5 * sx), with: .color(.white))
            context.stroke(Path(roundedRect: r(62, 8, 30, 66), cornerRadius: 5 * sx), with: .color(Paper.Ink.ink), lineWidth: 1)
            context.stroke(Path(r(62, 30, 30, 0.5)), with: .color(Paper.Ink.ink), lineWidth: 1)
            context.fill(Path(roundedRect: r(66, 16, 3, 10), cornerRadius: 1.5 * sx), with: .color(Paper.Ink.inkQuiet))
            context.fill(Path(roundedRect: r(66, 36, 3, 14), cornerRadius: 1.5 * sx), with: .color(Paper.Ink.inkQuiet))
        case .sunrise:
            context.fill(Path(ellipseIn: r(34, 26, 32, 32)), with: .color(gold))
            var hills = Path()
            hills.move(to: p(0, 60)); hills.addQuadLine(to: p(50, 56), control: p(25, 44))
            hills.addQuadLine(to: p(100, 54), control: p(75, 64)); hills.addLine(to: p(100, 76)); hills.addLine(to: p(0, 76)); hills.closeSubpath()
            context.fill(hills, with: .color(Paper.Ink.roseSoft))
        case .trophy:
            context.fill(Path(roundedRect: r(66, 20, 22, 24), cornerRadius: 6 * sx), with: .color(gold))
            context.fill(Path(r(74, 44, 6, 12)), with: .color(goldDark))
            context.fill(Path(roundedRect: r(66, 56, 22, 8), cornerRadius: 2 * sx), with: .color(goldDark))
            context.stroke(Path(ellipseIn: r(60, 24, 10, 12)), with: .color(goldDark), lineWidth: 2)
            context.stroke(Path(ellipseIn: r(84, 24, 10, 12)), with: .color(goldDark), lineWidth: 2)
            context.fill(Path(ellipseIn: r(10, 68, 56, 6)), with: .color(ground))
        case .bed:
            context.fill(Path(roundedRect: r(4, 46, 92, 18), cornerRadius: 4 * sx), with: .color(Paper.Ink.lavender))
            context.fill(Path(roundedRect: r(4, 38, 10, 32), cornerRadius: 3 * sx), with: .color(wood))
            context.fill(Path(roundedRect: r(12, 38, 28, 12), cornerRadius: 6 * sx), with: .color(.white))
            context.fill(Path(roundedRect: r(38, 42, 56, 16), cornerRadius: 6 * sx), with: .color(Paper.Ink.roseSoft))
            context.draw(Text("z z z").font(Paper.Typeface.title(9)).foregroundStyle(Paper.Ink.lavenderInk), at: p(60, 18))
        }
    }
}

private extension Path {
    /// A quadratic curve, named so the scene code reads top to bottom.
    mutating func addQuadLine(to end: CGPoint, control: CGPoint) {
        addQuadCurve(to: end, control: control)
    }
}

/// Preview host that loads the fonts before drawing.
private struct FunniesPreview: View {
    init() { FontRegistrar.registerAll() }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                FunniesStrip(panels: [
                    ComicPanel(id: 0, caption: "Only 7,112 the day before? Not today!", scene: .shoes),
                    ComicPanel(id: 1, caption: "Hill. Hill again. Why is it always hill?", scene: .hill),
                    ComicPanel(id: 2, caption: "9,412! I am basically an athlete.", scene: .couch)
                ])
                FunniesStrip(panels: [
                    ComicPanel(id: 0, caption: "Oh no. Rain.", scene: .rain),
                    ComicPanel(id: 1, caption: "Stairs? I eat stairs for breakfast.", scene: .stairs),
                    ComicPanel(id: 2, caption: "The fridge is calling.", scene: .fridge)
                ])
                FunniesStrip(panels: [
                    ComicPanel(id: 0, caption: "New day, new steps.", scene: .sunrise),
                    ComicPanel(id: 1, caption: "Where is my trophy?", scene: .trophy),
                    ComicPanel(id: 2, caption: "Rest day!", scene: .bed)
                ])
            }
            .padding()
        }
        .paperBackground()
    }
}

#Preview("Funnies, every scene") {
    FunniesPreview()
}
