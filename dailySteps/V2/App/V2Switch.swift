//
//  V2Switch.swift
//  dailySteps v2
//
//  One place that decides whether the app runs v2.
//  Debug builds (running from Xcode) use v2; release builds stay on v1 until v2 ships.
//  When v2 ships, set `isOn` to true for both, and later delete this file with v1.
//

import Foundation

enum V2Switch {
    #if DEBUG
    static let isOn = true
    #else
    static let isOn = false
    #endif

    /// The version whose "Extra! Extra!" welcome page users see once.
    static let whatsNewVersion = "2.0"
}
