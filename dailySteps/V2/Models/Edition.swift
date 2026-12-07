//
//  Edition.swift
//  dailySteps v2
//
//  One day's newspaper, as written by the Edition Engine.
//

import Foundation

struct Edition: Hashable {
    /// The day the story is about (yesterday, for today's paper).
    let storyDate: Date
    let issueNumber: Int

    let headline: String
    let deck: String
    /// Two short paragraphs for the two-column story.
    let story: [String]

    var gossip: GossipItem
    let comic: [ComicPanel]

    /// The numbers row and the sports box.
    let steps: Int
    let miles: Double
    let streak: Int
    let thisWeekSteps: Int
    let lastWeekSteps: Int

    /// Which templates were used, so the next days can avoid repeating them.
    let templateIDs: [String]

    /// From the Editor's Desk (the Newsroom), when you wrote that day's paper.
    var gossipImageURL: URL? = nil
    /// Where the gossip photo sits when cropped (set in the Newsroom). 0.5, 0.5 is the center.
    var gossipImagePosX: Double = 0.5
    var gossipImagePosY: Double = 0.5
    var comicStrip: ComicStrip? = nil
}

/// A hand-drawn comic strip from the Newsroom, shown instead of Pip's built-in panels.
struct ComicStrip: Hashable {
    let imageURL: URL
    let title: String
    let caption: String
}

struct GossipItem: Hashable {
    let headline: String
    let tagline: String
    let body: String
}

struct ComicPanel: Hashable, Identifiable {
    let id: Int
    let caption: String
    let scene: ComicScene
}

/// The little scenes the comic can draw. Each one is a prop plus Pip in a pose.
enum ComicScene: String, Codable, Hashable {
    case shoes, hill, couch, rain, stairs, fridge, sunrise, trophy, bed
}
