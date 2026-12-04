//
//  PastEditionView.swift
//  dailySteps v2
//
//  A back issue: the front page that was printed about a past day.
//

import SwiftUI

struct PastEditionView: View {
    let edition: Edition
    let summary: DaySummary

    @Environment(\.dismiss) private var dismiss

    private var printedOn: Date {
        Calendar.current.date(byAdding: .day, value: 1, to: summary.date) ?? summary.date
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Button {
                    dismiss()
                } label: {
                    Label("The Archive", systemImage: "chevron.left")
                        .font(Paper.Typeface.body(13, weight: .extraBold))
                        .foregroundStyle(Paper.Ink.ink)
                        .frame(minHeight: Paper.Space.tapTarget)
                }
                .buttonStyle(PressButtonStyle(sound: .rustle))

                VStack(spacing: 6) {
                    Kicker(text: "Back issue", color: Paper.Ink.inkQuiet)
                    Masthead(size: 40)
                    DatelineBar(leading: printedOn.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()),
                                center: "Issue No. \(edition.issueNumber)",
                                trailing: "Streak \(edition.streak)")
                }

                YesterdayStory(edition: edition,
                               kicker: "\(summary.date.formatted(.dateTime.weekday(.wide)))'s Front Page")
                    .padding(.top, 18)

                NumbersRow(steps: edition.steps,
                           miles: edition.miles.formatted(.number.precision(.fractionLength(1))),
                           streak: edition.streak)
                    .padding(.top, 16)

                if !edition.comic.isEmpty {
                    FunniesStrip(panels: edition.comic)
                        .padding(.top, 18)
                }

                VStack(alignment: .leading, spacing: 8) {
                    DoubleRule()
                    Text("From the Gossip Column")
                        .font(Paper.Typeface.italicBold(17))
                        .foregroundStyle(Paper.Ink.lavenderInk)
                    Text(edition.gossip.headline)
                        .font(Paper.Typeface.handCaps(26))
                        .foregroundStyle(Paper.Ink.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    if !edition.gossip.tagline.isEmpty {
                        Text(edition.gossip.tagline)
                            .font(Paper.Typeface.hand(17))
                            .foregroundStyle(Paper.Ink.inkSoft)
                    }
                }
                .padding(.top, 18)
            }
            .padding(.horizontal, Paper.Space.pageSide)
            .padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
        .paperBackground()
        .toolbar(.hidden, for: .navigationBar)
    }
}
