//
//  DesignGallery.swift
//  dailySteps v2
//
//  Every design-system piece on one screen, to check fonts, colors, sounds and haptics.
//  Open the "Design gallery" preview, or run it on a phone to hear the sounds.
//

import SwiftUI

struct DesignGallery: View {
    @State private var steps = 3_208
    @State private var showStamp = false
    @State private var picked = 8_000

    init() { FontRegistrar.registerAll() }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {

                VStack(spacing: 6) {
                    Masthead()
                    DatelineBar(leading: "Saturday, Dec. 5", center: "Issue No. 214", trailing: "Sunny 41°F")
                }

                VStack(alignment: .leading, spacing: 8) {
                    Kicker(text: "Front Page", color: Color(paperHex: 0x9E3550), background: Paper.Ink.blush)
                    Text("Local Walker Logs 9,412 Steps; Dog Requests a Nap")
                        .font(Paper.Typeface.headline(30))
                        .foregroundStyle(Paper.Ink.ink)
                    Text("Hill on Maple Street \"never stood a chance,\" say witnesses")
                        .font(Paper.Typeface.italic(15))
                        .foregroundStyle(Paper.Ink.inkSoft)
                    Text("Body copy is Nunito. It stays easy to read at small sizes and next to the serif headlines.")
                        .font(Paper.Typeface.body(14))
                        .foregroundStyle(Paper.Ink.ink)
                }

                VStack(alignment: .leading, spacing: 8) {
                    SectionHeader(title: "Today's Edition", label: "Goal \(picked.formatted())")
                    TypeColumnsProgress(steps: steps, goal: picked)
                    HStack {
                        Button("− 500 steps") { steps = max(0, steps - 500) }
                            .buttonStyle(ChipButtonStyle(isSelected: false))
                        Button("+ 500 steps") { steps += 500 }
                            .buttonStyle(ChipButtonStyle(isSelected: false))
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    SectionHeader(title: "The Gossip Column", label: "Section D", color: Paper.Ink.lavenderInk)
                    Text("Spotted on the Stairs! Sources Say She Did It Twice")
                        .font(Paper.Typeface.handCaps(28))
                        .foregroundStyle(Paper.Ink.ink)
                    Text("the elevator is not taking it well")
                        .font(Paper.Typeface.hand(18))
                        .foregroundStyle(Paper.Ink.inkSoft)
                }

                VStack(alignment: .leading, spacing: 8) {
                    SectionHeader(title: "Pick an Edition")
                    HStack {
                        ForEach([5_000, 8_000, 10_000], id: \.self) { goal in
                            Button(goal.formatted()) { picked = goal }
                                .buttonStyle(ChipButtonStyle(isSelected: picked == goal))
                        }
                    }
                }

                HStack(spacing: 18) {
                    PipView(look: .normal, size: 70)
                    PipView(look: .sunglasses, size: 70)
                    PipView(look: .sleepy, size: 70)
                }
                .frame(maxWidth: .infinity)

                HStack(alignment: .center, spacing: 12) {
                    PipView(size: 40, isAnimated: false)
                    Text("Pip's tip: a goal you hit most days beats a big one you miss.")
                        .font(Paper.Typeface.body(13))
                        .foregroundStyle(Paper.Ink.ink)
                }
                .noteBox(fill: Paper.Ink.lavender, border: Paper.Ink.lavenderInk)

                VStack(alignment: .leading, spacing: 8) {
                    SectionHeader(title: "Sounds", label: "Tap to hear")
                    HStack {
                        Button("Tick") {}.buttonStyle(ChipButtonStyle(isSelected: false, sound: .tick))
                        Button("Rustle") {}.buttonStyle(ChipButtonStyle(isSelected: false, sound: .rustle))
                        Button("Stamp") {}.buttonStyle(ChipButtonStyle(isSelected: false, sound: .stamp))
                    }
                    HStack {
                        Button("Send") {}.buttonStyle(ChipButtonStyle(isSelected: false, sound: .send))
                        Button("Press") {}.buttonStyle(ChipButtonStyle(isSelected: false, sound: .press))
                    }
                }

                VStack(spacing: 14) {
                    Button("Approve for print") {
                        showStamp = false
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { showStamp = true }
                    }
                    .buttonStyle(PrimaryPaperButtonStyle())
                    if showStamp {
                        Stamp(text: "Goal Approved: \(picked.formatted())")
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(minHeight: 120, alignment: .top)
            }
            .padding(.horizontal, Paper.Space.pageSide)
            .padding(.vertical, 20)
        }
        .paperBackground()
    }
}

#Preview("Design gallery") {
    DesignGallery()
}
