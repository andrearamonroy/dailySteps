//
//  SuccessPopup.swift
//  dailySteps v2
//
//  The one look for every success message in the paper: a dimmed page, a paper card
//  with Pip, a rubber stamp, a line of copy and two ways out. Use it for every
//  "it worked" moment so they all feel the same.
//

import SwiftUI

struct SuccessPopup: View {
    let stamp: String
    var stampColor: Color = Paper.Ink.rose
    var pipLook: PipView.Look = .normal
    let message: String
    var note: String? = nil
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
                PipView(look: pipLook, size: 64)
                Stamp(text: stamp, color: stampColor)
                Text(message)
                    .font(Paper.Typeface.italic(15))
                    .foregroundStyle(Paper.Ink.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if let note {
                    Text(note)
                        .font(Paper.Typeface.body(12))
                        .foregroundStyle(Paper.Ink.inkSoft)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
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

#Preview("Success popup") {
    SuccessPopupPreviewHost()
}

private struct SuccessPopupPreviewHost: View {
    init() { FontRegistrar.registerAll() }
    var body: some View {
        SuccessPopup(stamp: "Vote Filed", stampColor: Paper.Ink.lavenderInk, pipLook: .sunglasses,
                     message: "Your pick: Obviously, yes",
                     note: "Pip admires your confidence. Results run in tomorrow's paper.",
                     backTitle: "Front Page", onBack: {}, onStay: {})
            .paperBackground()
    }
}
