//
//  EditorsDeskService.swift
//  dailySteps v2
//
//  The Editor's Desk: the comic and gossip you write each day in the Newsroom.
//  Every reader gets the same one for a given date, like a real paper.
//
//  How it works:
//  • The app asks Supabase for the row whose run_date is today (published only).
//  • The answer is saved on the phone, so the paper still works offline and
//    back issues in the Archive keep the comic and gossip they ran with.
//  • No row, no internet, or Supabase not set up: Pip's built-in comic and gossip run instead.
//

import Foundation

/// One day's hand-written content, as stored in the `daily_editions` table.
struct EditorsDesk: Codable, Hashable {
    let runDate: String
    let gossipHeadline: String?
    let gossipTagline: String?
    let gossipBody: String?
    let gossipImageUrl: String?
    let comicTitle: String?
    let comicCaption: String?
    let comicImageUrl: String?
    /// Where the gossip photo sits when it's cropped: 0 = left/top, 0.5 = center, 1 = right/bottom.
    let gossipImagePosX: Double?
    let gossipImagePosY: Double?

    var gossipImageURL: URL? { Self.url(gossipImageUrl) }
    var comicImageURL: URL? { Self.url(comicImageUrl) }

    var hasGossip: Bool { !(gossipHeadline ?? "").trimmingCharacters(in: .whitespaces).isEmpty }

    private static func url(_ text: String?) -> URL? {
        guard let text, !text.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
        return URL(string: text)
    }
}

final class EditorsDeskService: @unchecked Sendable {
    static let shared = EditorsDeskService()

    private let defaults = UserDefaults(suiteName: "group.com.andrearamonroy.dailySteps") ?? .standard
    private let session: URLSession
    private let lock = NSLock()
    /// Dates we asked about recently and found nothing, so we don't ask again on every screen.
    private var recentlyEmpty: [String: Date] = [:]

    init() {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 8
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        session = URLSession(configuration: configuration)
    }

    /// The saved desk for a date, without going online. Used by the Archive.
    func cached(for date: Date) -> EditorsDesk? {
        guard let data = defaults.data(forKey: Self.cacheKey(for: date)) else { return nil }
        return try? JSONDecoder().decode(EditorsDesk.self, from: data)
    }

    /// Today's desk: from Supabase if it answers, otherwise the saved copy.
    func desk(for date: Date = Date()) async -> EditorsDesk? {
        let key = RumorMillStore.key(for: date)
        guard SupabaseConfig.isConfigured else {
            print("editors desk: Supabase isn't set up in SupabaseConfig.swift")
            return cached(for: date)
        }
        guard !wasRecentlyEmpty(key) else { return cached(for: date) }

        guard let fetched = await fetch(dayKey: key) else { return cached(for: date) }
        if let desk = fetched.first {
            print("editors desk: loaded the \(key) edition (gossip: \(desk.hasGossip ? "yes" : "no"), comic: \(desk.comicImageURL == nil ? "no" : "yes"))")
            if let data = try? JSONEncoder().encode(desk) {
                defaults.set(data, forKey: Self.cacheKey(for: date))
            }
            Task { await RemoteImageCache.shared.prefetch([desk.gossipImageURL, desk.comicImageURL].compactMap { $0 }) }
            return desk
        }
        print("editors desk: nothing published for \(key) yet")
        markEmpty(key)
        return cached(for: date)
    }

    // MARK: - Network

    /// nil means "couldn't ask"; an empty array means "asked, nothing published for that day".
    private func fetch(dayKey: String) async -> [EditorsDesk]? {
        var components = URLComponents(string: SupabaseConfig.url + "/rest/v1/daily_editions")
        components?.queryItems = [
            // Every column, so new Newsroom fields never break older versions of the app.
            URLQueryItem(name: "select", value: "*"),
            URLQueryItem(name: "run_date", value: "eq.\(dayKey)"),
            URLQueryItem(name: "published", value: "is.true"),
            URLQueryItem(name: "limit", value: "1")
        ]
        guard let url = components?.url else { return nil }

        var request = URLRequest(url: url)
        request.setValue(SupabaseConfig.anonKey, forHTTPHeaderField: "apikey")
        // Older "anon" keys are JWTs and also go in Authorization. New publishable keys
        // (sb_publishable_…) are not JWTs and only go in the apikey header.
        if SupabaseConfig.anonKey.hasPrefix("eyJ") {
            request.setValue("Bearer \(SupabaseConfig.anonKey)", forHTTPHeaderField: "Authorization")
        }
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                print("editors desk: unexpected response \(String(describing: (response as? HTTPURLResponse)?.statusCode))")
                return nil
            }
            let decoder = JSONDecoder()
            decoder.keyDecodingStrategy = .convertFromSnakeCase
            return try decoder.decode([EditorsDesk].self, from: data)
        } catch {
            print("editors desk: \(error.localizedDescription)")
            return nil
        }
    }

    // MARK: - Helpers

    private static func cacheKey(for date: Date) -> String {
        "v2.editorsDesk.\(RumorMillStore.key(for: date))"
    }

    private func wasRecentlyEmpty(_ key: String) -> Bool {
        lock.lock(); defer { lock.unlock() }
        guard let checked = recentlyEmpty[key] else { return false }
        return Date().timeIntervalSince(checked) < 10 * 60
    }

    private func markEmpty(_ key: String) {
        lock.lock(); defer { lock.unlock() }
        recentlyEmpty[key] = Date()
    }
}

// MARK: - Putting the desk into the paper

extension Edition {
    /// Swaps in your hand-written gossip and comic, when that day has them.
    mutating func apply(_ desk: EditorsDesk?) {
        guard let desk else { return }
        if desk.hasGossip {
            gossip = GossipItem(headline: desk.gossipHeadline ?? gossip.headline,
                                tagline: desk.gossipTagline ?? "",
                                body: desk.gossipBody ?? "")
        }
        gossipImageURL = desk.gossipImageURL
        gossipImagePosX = min(1, max(0, desk.gossipImagePosX ?? 0.5))
        gossipImagePosY = min(1, max(0, desk.gossipImagePosY ?? 0.5))
        if let image = desk.comicImageURL {
            comicStrip = ComicStrip(imageURL: image,
                                    title: desk.comicTitle ?? "",
                                    caption: desk.comicCaption ?? "")
        }
    }
}
