//
//  EditionTemplates.swift
//  dailySteps v2
//
//  The shape of Resources/Editions/EditionTemplates.json.
//  Later, a newer copy can be downloaded and passed to EditionEngine(templates:).
//

import Foundation

protocol TaggedTemplate {
    var id: String { get }
    var when: [String] { get }
}

struct EditionTemplates: Decodable {
    struct Headline: Decodable, TaggedTemplate {
        let id: String
        let when: [String]
        let headline: String
        let deck: String
    }
    struct Story: Decodable, TaggedTemplate {
        let id: String
        let when: [String]
        let paragraphs: [String]
    }
    struct Gossip: Decodable, TaggedTemplate {
        let id: String
        let when: [String]
        let headline: String
        let tagline: String
        let body: String
    }
    struct Comic: Decodable, TaggedTemplate {
        struct Panel: Decodable {
            let caption: String
            let scene: ComicScene
        }
        let id: String
        let when: [String]
        let panels: [Panel]
    }
    struct Proof: Decodable, TaggedTemplate {
        let id: String
        let when: [String]
        let text: String
    }

    let headlines: [Headline]
    let stories: [Story]
    let gossip: [Gossip]
    let comics: [Comic]
    let earlyProof: [Proof]

    static let empty = EditionTemplates(headlines: [], stories: [], gossip: [], comics: [], earlyProof: [])

    /// Reads the bundled JSON. If it is missing or broken, the engine still works with
    /// its built-in fallback lines, and the console says why.
    static func loadFromBundle(_ bundle: Bundle = .main) -> EditionTemplates {
        guard let url = bundle.url(forResource: "EditionTemplates", withExtension: "json") else {
            print("⚠️ EditionTemplates.json is missing from the app bundle")
            return .empty
        }
        do {
            return try JSONDecoder().decode(EditionTemplates.self, from: Data(contentsOf: url))
        } catch {
            print("⚠️ EditionTemplates.json could not be read: \(error)")
            return .empty
        }
    }
}
