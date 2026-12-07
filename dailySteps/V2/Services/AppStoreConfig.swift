//
//  AppStoreConfig.swift
//  dailySteps v2
//
//  The app's App Store ID, for the "Rate The Daily Steps" button.
//  Find it in App Store Connect → The Daily Steps → App Information → Apple ID (a number).
//

import Foundation

enum AppStoreConfig {
    static let appID = "6759303366"

    /// Opens the App Store straight to the "Write a Review" screen.
    static var writeReviewURL: URL? {
        guard !appID.isEmpty else { return nil }
        return URL(string: "https://apps.apple.com/app/id\(appID)?action=write-review")
    }
}
