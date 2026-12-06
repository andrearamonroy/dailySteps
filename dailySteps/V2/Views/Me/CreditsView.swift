//
//  CreditsView.swift
//  dailySteps v2
//
//  Credits and the font licenses. The SIL Open Font License asks that the
//  copyright notices and license travel with the fonts; this page is where they live.
//

import SwiftUI

struct CreditsView: View {
    private let fonts: [(name: String, use: String, copyright: String)] = [
        ("UnifrakturMaguntia", "The masthead",
         "Copyright (c) 2010, j. 'mach' wust (http://sourceforge.net/projects/unifraktur)"),
        ("Fraunces", "Headlines",
         "Copyright 2018 The Fraunces Project Authors (https://github.com/undercasetype/Fraunces)"),
        ("Nunito", "Body text and labels",
         "Copyright 2014 The Nunito Project Authors (https://github.com/googlefonts/nunito)"),
        ("Patrick Hand", "The Gossip Column and comics",
         "Copyright (c) 2010-2012 Patrick Wagesreiter (mail@patrickwagesreiter.at)")
    ]

    private var licenseText: String {
        guard let url = Bundle.main.url(forResource: "Fraunces-OFL", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else {
            return "Licensed under the SIL Open Font License, Version 1.1. https://openfontlicense.org"
        }
        // Drop the Fraunces copyright line: the license itself is the same for every font.
        return text.components(separatedBy: "\n").drop { !$0.hasPrefix("This Font Software") }.joined(separator: "\n")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                BackLink(title: "Press Pass")
                VStack(spacing: 6) {
                    Masthead(size: 30)
                    DatelineBar(leading: "Back page", center: "Credits", trailing: "Thank you")
                }

                Text("Who Made This Paper")
                    .font(Paper.Typeface.headline(26))
                    .foregroundStyle(Paper.Ink.ink)
                    .padding(.top, 16)
                    .accessibilityAddTraits(.isHeader)
                Text("Written by Andrea, reported by Pip, staff pigeon. Step counts come from Apple Health.")
                    .font(Paper.Typeface.italic(15))
                    .foregroundStyle(Paper.Ink.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)

                SectionHeader(title: "Typefaces", label: "SIL Open Font License")
                    .padding(.top, 20)
                ForEach(fonts, id: \.name) { font in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(font.name)
                                .font(Paper.Typeface.title(16))
                                .foregroundStyle(Paper.Ink.ink)
                            Spacer()
                            Kicker(text: font.use, color: Paper.Ink.inkQuiet)
                        }
                        Text(font.copyright)
                            .font(Paper.Typeface.body(12))
                            .foregroundStyle(Paper.Ink.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, 10)
                    .overlay(alignment: .bottom) { ThinRule() }
                }

                SectionHeader(title: "The License")
                    .padding(.top, 20)
                Text(licenseText)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(Paper.Ink.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
                    .textSelection(.enabled)
            }
            .padding(.horizontal, Paper.Space.pageSide)
            .padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
        .paperBackground()
        .toolbar(.hidden, for: .navigationBar)
    }
}

/// "Credits ›" at the bottom of the Me page.
struct CreditsLink: View {
    @Environment(\.book) private var book

    var body: some View {
        Button("Credits \u{203A}") {
            book?.push { CreditsView() }
        }
        .buttonStyle(TicketButtonStyle(fill: Paper.Ink.card, ink: Paper.Ink.ink, sound: .rustle))
    }
}
