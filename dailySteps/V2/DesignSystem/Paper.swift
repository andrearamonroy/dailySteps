//
//  Paper.swift
//  dailySteps v2
//
//  Design tokens for the newspaper look: colors, typefaces and spacing.
//  Every v2 screen takes its colors and fonts from here, never from literals.
//

import SwiftUI
import CoreText

// MARK: - Colors

extension Color {
    /// Builds a color from a hex number like 0xFBF3E6.
    init(paperHex hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

enum Paper {

    enum Ink {
        // Paper and ink
        static let paper      = Color(paperHex: 0xFBF3E6)
        static let card       = Color.white
        static let ink        = Color(paperHex: 0x4A3328)
        static let inkSoft    = Color(paperHex: 0x6E5446)
        static let inkQuiet   = Color(paperHex: 0x7A5A48)
        static let rule       = Color(paperHex: 0xD9C7B3)
        static let faded      = Color(paperHex: 0xA08876)

        // Accent
        static let rose       = Color(paperHex: 0xC2536B)
        static let roseSoft   = Color(paperHex: 0xE98A9F)

        // Pastel section tints and their readable ink
        static let blush      = Color(paperHex: 0xFFD6DE)
        static let peach      = Color(paperHex: 0xFFE3D6)
        static let mint       = Color(paperHex: 0xDDF1E8)
        static let mintInk    = Color(paperHex: 0x2F6B4E)
        static let butter     = Color(paperHex: 0xFFF0C2)
        static let butterInk  = Color(paperHex: 0x7A5A10)
        static let lavender   = Color(paperHex: 0xF3ECFA)
        static let lavenderInk = Color(paperHex: 0x6C4F95)
        static let sky        = Color(paperHex: 0xEAF0FB)

        // Type-column progress
        static let columnOff  = Color(paperHex: 0xEADCCB)

        // Pip
        static let pipBody    = Color(paperHex: 0xC9D3E8)
        static let pipHat     = Color(paperHex: 0xE98A9F)
        static let pipHatBand = Color(paperHex: 0xC2536B)
        static let beak       = Color(paperHex: 0xF2B544)
        static let cheek      = Color(paperHex: 0xF7A9B8)
    }

    // MARK: - Typefaces

    /// Font names are the PostScript names of the files in V2/Fonts.
    /// Every style is tied to a text style so it grows with Dynamic Type.
    enum Typeface {
        static func masthead(_ size: CGFloat) -> Font {
            .custom("UnifrakturMaguntia", size: size, relativeTo: .largeTitle)
        }
        /// Big serif headlines (Fraunces ExtraBold).
        static func headline(_ size: CGFloat, relativeTo style: Font.TextStyle = .title) -> Font {
            .custom("DSFraunces-ExtraBold", size: size, relativeTo: style)
        }
        /// Smaller serif titles (Fraunces SemiBold).
        static func title(_ size: CGFloat, relativeTo style: Font.TextStyle = .headline) -> Font {
            .custom("DSFraunces-SemiBold", size: size, relativeTo: style)
        }
        /// Italic serif for decks, section names and links.
        static func italic(_ size: CGFloat, relativeTo style: Font.TextStyle = .body) -> Font {
            .custom("DSFraunces-Italic", size: size, relativeTo: style)
        }
        static func italicBold(_ size: CGFloat, relativeTo style: Font.TextStyle = .headline) -> Font {
            .custom("DSFraunces-BoldItalic", size: size, relativeTo: style)
        }
        /// Rounded sans for body text and labels (Nunito).
        static func body(_ size: CGFloat, weight: BodyWeight = .medium, relativeTo style: Font.TextStyle = .body) -> Font {
            .custom(weight.fontName, size: size, relativeTo: style)
        }
        /// Hand lettering for gossip (Patrick Hand).
        static func hand(_ size: CGFloat, relativeTo style: Font.TextStyle = .title3) -> Font {
            .custom("PatrickHand-Regular", size: size, relativeTo: style)
        }
        /// Hand lettering in small caps for gossip headlines.
        static func handCaps(_ size: CGFloat, relativeTo style: Font.TextStyle = .title2) -> Font {
            .custom("PatrickHandSC-Regular", size: size, relativeTo: style)
        }

        enum BodyWeight {
            case medium, bold, extraBold
            var fontName: String {
                switch self {
                case .medium: return "DSNunito-Medium"
                case .bold: return "DSNunito-Bold"
                case .extraBold: return "DSNunito-ExtraBold"
                }
            }
        }
    }

    // MARK: - Spacing

    enum Space {
        static let pageSide: CGFloat = 18
        static let section: CGFloat = 16
        static let tight: CGFloat = 6
        static let item: CGFloat = 10
        static let corner: CGFloat = 6
        static let tapTarget: CGFloat = 44
    }
}

// MARK: - Font registration

/// Registers the bundled fonts once, at launch, so Info.plist needs no UIAppFonts entry.
/// Call `FontRegistrar.registerAll()` before the first v2 view appears (V2RootView does this).
enum FontRegistrar {
    private static var isRegistered = false

    static let fileNames = [
        "UnifrakturMaguntia-Book",
        "DSFraunces-SemiBold",
        "DSFraunces-ExtraBold",
        "DSFraunces-Italic",
        "DSFraunces-SemiBoldItalic",
        "DSFraunces-BoldItalic",
        "DSNunito-Medium",
        "DSNunito-Bold",
        "DSNunito-ExtraBold",
        "PatrickHand-Regular",
        "PatrickHandSC-Regular"
    ]

    static func registerAll() {
        guard !isRegistered else { return }
        isRegistered = true
        for name in fileNames {
            guard let url = Bundle.main.url(forResource: name, withExtension: "ttf") else {
                print("⚠️ v2 font missing from the app bundle: \(name).ttf")
                continue
            }
            var error: Unmanaged<CFError>?
            if !CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error) {
                // Already registered is fine (for example in previews); anything else is worth seeing.
                if let err = error?.takeRetainedValue() {
                    print("Font registration note for \(name): \(err)")
                }
            }
        }
    }
}
