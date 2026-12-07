//
//  GossipView.swift
//  dailySteps v2
//
//  Page D2, The Gossip Column. Opened from the gossip teaser on the Front Page.
//

import SwiftUI

struct GossipView: View {
    let edition: Edition?

    @Environment(AppModel.self) private var model
    @Environment(\.book) private var book
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: GossipViewModel?
    @State private var tipFiled = false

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
                let created = GossipViewModel(model: model, edition: edition)
                viewModel = created
                await created.load()
            }
        }
    }

    private func content(_ viewModel: GossipViewModel) -> some View {
        ZStack {
            page(viewModel)
            if viewModel.showsVoteFiled, let pick = viewModel.pickText {
                SuccessPopup(stamp: "Vote Filed",
                             stampColor: Paper.Ink.lavenderInk,
                             pipLook: .sunglasses,
                             message: pick,
                             note: viewModel.pickReply,
                             backTitle: "Front Page",
                             onBack: { goBack() },
                             onStay: { withAnimation(.easeOut(duration: 0.2)) { viewModel.dismissVoteFiled() } })
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .overlay {
            if tipFiled {
                SuccessPopup(stamp: "Tip Filed",
                             stampColor: Paper.Ink.lavenderInk,
                             pipLook: .sunglasses,
                             message: "The newsroom has your scoop. If it runs, you'll spot it in the Gossip Column.",
                             note: "Pip reads every tip before anything is printed.",
                             backTitle: "Front Page",
                             onBack: { goBack() },
                             onStay: { withAnimation(.easeOut(duration: 0.2)) { tipFiled = false } })
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.2), value: viewModel.showsVoteFiled)
    }

    private func goBack() {
        if let book { book.pop() } else { dismiss() }
    }

    private func page(_ viewModel: GossipViewModel) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                BackLink(title: "Front Page")

                VStack(spacing: 4) {
                    Masthead(size: 22)
                    Text("The Gossip Column")
                        .font(Paper.Typeface.handCaps(42))
                        .foregroundStyle(Paper.Ink.lavenderInk)
                        .accessibilityAddTraits(.isHeader)
                    DatelineBar(leading: "Section D", center: "Fresh gossip daily, 7 AM", trailing: viewModel.datelineDate)
                }

                exclusive(viewModel)
                    .padding(.top, 14)

                blindItem(viewModel)
                    .padding(.top, 16)

                RumorMill(viewModel: viewModel)
                    .padding(.top, 16)

                TipBox { withAnimation(.easeOut(duration: 0.2)) { tipFiled = true } }
                    .padding(.top, 20)
            }
            .padding(.horizontal, Paper.Space.pageSide)
            .padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
    }

    private func exclusive(_ viewModel: GossipViewModel) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Kicker(text: "Exclusive", color: Paper.Ink.lavenderInk, background: Paper.Ink.lavender)
            Text(viewModel.headline)
                .font(Paper.Typeface.handCaps(34))
                .foregroundStyle(Paper.Ink.ink)
                .fixedSize(horizontal: false, vertical: true)
            if !viewModel.tagline.isEmpty {
                Text(viewModel.tagline)
                    .font(Paper.Typeface.hand(19))
                    .foregroundStyle(Paper.Ink.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(spacing: 4) {
                Group {
                    if let edition = viewModel.edition, let photo = edition.gossipImageURL {
                        RemoteImage(url: photo, position: UnitPoint(x: edition.gossipImagePosX, y: edition.gossipImagePosY)) {
                            PaparazziArt()
                        }
                    } else {
                        PaparazziArt()
                    }
                }
                    .frame(height: 210)
                    .frame(maxWidth: .infinity)
                    .clipped()
                    .background(RoundedRectangle(cornerRadius: 6).fill(Color(paperHex: 0xFDF6EC)))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Paper.Ink.ink, lineWidth: 1.5))
                Text("Exclusive photo by Pip, who refuses to reveal his sources.")
                    .font(Paper.Typeface.hand(15))
                    .foregroundStyle(Paper.Ink.inkSoft)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 4)
            if !viewModel.body.isEmpty {
                HStack(alignment: .top, spacing: 5) {
                    Text(String(viewModel.body.prefix(1)))
                        .font(Paper.Typeface.handCaps(44))
                        .foregroundStyle(Paper.Ink.lavenderInk)
                        .padding(.top, -6)
                        .accessibilityHidden(true)
                    Text(String(viewModel.body.dropFirst()))
                        .font(Paper.Typeface.body(14))
                        .foregroundStyle(Paper.Ink.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityLabel(viewModel.body)
                }
                .padding(.top, 4)
            }
        }
    }

    private func blindItem(_ viewModel: GossipViewModel) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Blind Item")
                .font(Paper.Typeface.handCaps(21))
                .foregroundStyle(Paper.Ink.lavenderInk)
            Text(viewModel.blindItem)
                .font(Paper.Typeface.body(13))
                .foregroundStyle(Paper.Ink.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .noteBox(fill: Paper.Ink.lavender, border: Paper.Ink.lavenderInk)
    }
}

// MARK: - Rumor Mill

struct RumorMill: View {
    let viewModel: GossipViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            DoubleRule()
            HStack(alignment: .firstTextBaseline) {
                Text("The Rumor Mill")
                    .font(Paper.Typeface.handCaps(26))
                    .foregroundStyle(Paper.Ink.lavenderInk)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Kicker(text: "Cast your vote", color: Paper.Ink.inkQuiet)
            }

            if let result = viewModel.yesterdayResult {
                VStack(alignment: .leading, spacing: 2) {
                    Text(result.title)
                        .font(Paper.Typeface.handCaps(20))
                        .foregroundStyle(Paper.Ink.rose)
                    Text(result.detail)
                        .font(Paper.Typeface.body(13))
                        .foregroundStyle(Paper.Ink.ink)
                }
                .padding(.bottom, 4)
            }

            Text(viewModel.question)
                .font(Paper.Typeface.title(18))
                .foregroundStyle(Paper.Ink.ink)
                .fixedSize(horizontal: false, vertical: true)

            if let pickText = viewModel.pickText {
                VStack(spacing: 8) {
                    Text(pickText)
                        .font(Paper.Typeface.hand(19))
                        .foregroundStyle(Paper.Ink.ink)
                    if let reply = viewModel.pickReply {
                        Text(reply)
                            .font(Paper.Typeface.body(13))
                            .foregroundStyle(Paper.Ink.inkSoft)
                            .multilineTextAlignment(.center)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
            } else {
                HStack(spacing: 8) {
                    voteButton("Obviously, yes", fill: Paper.Ink.peach) { viewModel.vote(saysYes: true) }
                    voteButton("The couch will win", fill: Paper.Ink.paper) { viewModel.vote(saysYes: false) }
                }
            }

            if let record = viewModel.recordText {
                Text(record)
                    .font(Paper.Typeface.body(12, weight: .extraBold))
                    .foregroundStyle(Paper.Ink.inkQuiet)
            }
            DoubleRule()
        }
    }

    private func voteButton(_ title: String, fill: Color, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.easeOut(duration: 0.2)) { action() }
        } label: {
            Text(title)
                .font(Paper.Typeface.hand(18))
                .foregroundStyle(Paper.Ink.ink)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(RoundedRectangle(cornerRadius: Paper.Space.corner).fill(fill))
                .overlay(RoundedRectangle(cornerRadius: Paper.Space.corner).stroke(Paper.Ink.ink, lineWidth: 1.5))
        }
        .buttonStyle(RaisedButtonStyle(sound: .stamp))
    }
}

// MARK: - Illustration

/// Pip in sunglasses with a camera, mid-flash: the paparazzi photo for every exclusive.
struct PaparazziArt: View {
    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            ZStack {
                Canvas { context, size in
                    // Brick wall in the background
                    let brick = Color(paperHex: 0xF3D9C4)
                    let rows = 6
                    let rowHeight = size.height / CGFloat(rows)
                    for row in 0..<rows {
                        let offset: CGFloat = row % 2 == 0 ? 0 : 30
                        var x: CGFloat = -offset
                        while x < size.width {
                            let rect = CGRect(x: x + 2, y: CGFloat(row) * rowHeight + 2, width: 56, height: rowHeight - 4)
                            context.fill(Path(roundedRect: rect, cornerRadius: 3), with: .color(brick.opacity(0.55)))
                            x += 60
                        }
                    }
                    // Flash burst
                    let center = CGPoint(x: size.width * 0.30, y: size.height * 0.42)
                    var burst = Path()
                    for index in 0..<12 {
                        let angle = Double(index) / 12 * 2 * .pi
                        let inner = CGPoint(x: center.x + cos(angle) * 22, y: center.y + sin(angle) * 22)
                        let outer = CGPoint(x: center.x + cos(angle) * 46, y: center.y + sin(angle) * 46)
                        burst.move(to: inner)
                        burst.addLine(to: outer)
                    }
                    context.stroke(burst, with: .color(Color(paperHex: 0xF2B544)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    // Camera
                    let cameraBody = CGRect(x: center.x - 24, y: center.y - 16, width: 48, height: 32)
                    context.fill(Path(roundedRect: cameraBody, cornerRadius: 5), with: .color(Paper.Ink.ink))
                    context.fill(Path(roundedRect: CGRect(x: center.x - 18, y: center.y - 22, width: 14, height: 8), cornerRadius: 2), with: .color(Paper.Ink.ink))
                    context.fill(Path(ellipseIn: CGRect(x: center.x - 10, y: center.y - 10, width: 20, height: 20)), with: .color(Paper.Ink.pipBody))
                    context.stroke(Path(ellipseIn: CGRect(x: center.x - 10, y: center.y - 10, width: 20, height: 20)), with: .color(.white), lineWidth: 2)
                    // "snap!"
                    context.draw(Text("snap!").font(Paper.Typeface.hand(22)).foregroundStyle(Paper.Ink.rose),
                                 at: CGPoint(x: size.width * 0.80, y: size.height * 0.18))
                }
                PipView(look: .sunglasses, size: min(w, h) * 0.55)
                    .position(x: w * 0.60, y: h * 0.58)
            }
        }
        .accessibilityLabel("Pip the pigeon in sunglasses, taking a flash photo")
    }
}

#Preview("Gossip Column") {
    GossipPreviewHost()
}

private struct GossipPreviewHost: View {
    init() { FontRegistrar.registerAll() }
    var body: some View {
        NavigationStack {
            GossipView(edition: nil)
        }
        .environment(AppModel.preview())
    }
}
