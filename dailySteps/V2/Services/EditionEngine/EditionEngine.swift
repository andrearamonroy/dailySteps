//
//  EditionEngine.swift
//  dailySteps v2
//
//  Turns step data into the day's newspaper.
//
//  How it works:
//   1. Signals: read the days and work out facts ("goal met", "up 20%", "late-night steps"...).
//      Each fact is a tag.
//   2. Templates: EditionTemplates.json holds headlines, stories, gossip, comics and
//      Early Proof lines. Each template lists the tags it needs in "when".
//   3. Pick: among the templates whose tags all match, keep the most specific ones,
//      skip any used recently, then pick one with a random generator seeded by the date,
//      so the same day always prints the same paper.
//   4. Fill: replace {slots} with the day's numbers.
//
//  New jokes = new entries in the JSON. No code changes needed.
//

import Foundation

final class EditionEngine {
    static let shared = EditionEngine()

    private let templates: EditionTemplates

    init(templates: EditionTemplates? = nil) {
        self.templates = templates ?? EditionTemplates.loadFromBundle()
    }

    // MARK: - Today's paper (about yesterday)

    /// Builds the edition about the second-to-last day in `days` (yesterday).
    /// - Parameters:
    ///   - days: daily summaries, oldest first, ending with today.
    ///   - recentlyUsed: template ids printed in the last 30 days, to avoid repeats.
    func makeEdition(days: [DaySummary],
                     goal: Int,
                     restWeekdays: Set<Int>,
                     joinedDate: Date,
                     recentlyUsed: Set<String> = [],
                     today: Date = Date()) -> Edition? {
        guard days.count >= 2 else { return nil }
        let completed = Array(days.dropLast())          // every day before today
        guard let storyDay = completed.last else { return nil }
        let signals = DaySignals(day: storyDay,
                                 history: completed,
                                 goal: goal,
                                 restWeekdays: restWeekdays,
                                 todaySteps: days.last?.steps ?? 0)
        var rng = SeededGenerator(date: storyDay.date)
        let slots = signals.slots

        let headline = pick(templates.headlines, tags: signals.tags, avoid: recentlyUsed, rng: &rng)
        let story = pick(templates.stories, tags: signals.tags, avoid: recentlyUsed, rng: &rng)
        let gossip = pick(templates.gossip, tags: signals.tags, avoid: recentlyUsed, rng: &rng)
        let comic = pick(templates.comics, tags: signals.tags, avoid: recentlyUsed, rng: &rng)

        let calendar = Calendar.current
        let issue = (calendar.dateComponents([.day],
                                             from: calendar.startOfDay(for: joinedDate),
                                             to: calendar.startOfDay(for: today)).day ?? 0) + 1

        return Edition(
            storyDate: storyDay.date,
            issueNumber: max(1, issue),
            headline: fill(headline?.headline ?? "{steps} Steps Logged; Pip Files His Report", slots),
            deck: fill(headline?.deck ?? "", slots),
            story: (story?.paragraphs ?? []).map { fill($0, slots) },
            gossip: GossipItem(
                headline: fill(gossip?.headline ?? "Shoe Drama!", slots),
                tagline: fill(gossip?.tagline ?? "", slots),
                body: fill(gossip?.body ?? "", slots)
            ),
            comic: (comic?.panels ?? []).enumerated().map { index, panel in
                ComicPanel(id: index, caption: fill(panel.caption, slots), scene: panel.scene)
            },
            steps: storyDay.steps,
            miles: signals.miles,
            streak: signals.streak,
            thisWeekSteps: signals.thisWeekSteps,
            lastWeekSteps: signals.lastWeekSteps,
            templateIDs: [headline?.id, story?.id, gossip?.id, comic?.id].compactMap { $0 }
        )
    }

    // MARK: - Early Proof (today, live)

    /// The headline that rewrites itself through the day as steps come in.
    func earlyProof(steps: Int, goal: Int, isRestDay: Bool, now: Date = Date()) -> String {
        var tags: Set<String> = []
        let hour = Calendar.current.component(.hour, from: now)
        tags.insert(hour < 11 ? "morning" : (hour < 17 ? "midday" : "evening"))

        let goal = max(goal, 1)
        // Where you "should" be if steps were spread from 7 AM to 10 PM.
        let minute: Int = Calendar.current.component(.minute, from: now)
        let minutesSinceSeven: Int = max(0, (hour - 7) * 60 + minute)
        let expected: Double = min(1, Double(minutesSinceSeven) / 900)
        let progress: Double = Double(steps) / Double(goal)

        if isRestDay { tags.insert("restDay") }
        if steps >= goal { tags.insert("done") }
        else if progress >= 0.85 { tags.insert("almost") }
        else if steps < 500 { tags.insert("notStarted") }
        else if progress + 0.05 >= expected { tags.insert("onTrack") }
        else { tags.insert("behind") }

        var rng = SeededGenerator(date: now, salt: UInt64(hour))
        let template = pick(templates.earlyProof, tags: tags, avoid: [], rng: &rng)
        let slots: [String: String] = [
            "steps": steps.formatted(),
            "stepsLeft": max(0, goal - steps).formatted(),
            "goal": goal.formatted(),
            "weekday": now.formatted(.dateTime.weekday(.wide))
        ]
        return fill(template?.text ?? "Story Developing: {steps} Steps and Counting", slots)
    }

    // MARK: - Picking and filling

    private func pick<T: TaggedTemplate>(_ items: [T], tags: Set<String>, avoid: Set<String>,
                                         rng: inout SeededGenerator) -> T? {
        let matching = items.filter { Set($0.when).isSubset(of: tags) }
        guard let best = matching.map({ $0.when.count }).max() else { return nil }
        let mostSpecific = matching.filter { $0.when.count == best }
        let fresh = mostSpecific.filter { !avoid.contains($0.id) }
        let pool = fresh.isEmpty ? mostSpecific : fresh
        return pool.randomElement(using: &rng)
    }

    private func fill(_ text: String, _ slots: [String: String]) -> String {
        var result = text
        for (key, value) in slots {
            result = result.replacingOccurrences(of: "{\(key)}", with: value)
        }
        return result
    }
}

// MARK: - Signals

/// Facts about one finished day, turned into tags and template slots.
struct DaySignals {
    let tags: Set<String>
    let slots: [String: String]
    let miles: Double
    let streak: Int
    let thisWeekSteps: Int
    let lastWeekSteps: Int

    /// Average stride: about 2,100 steps per mile. Replace with HealthKit distance later.
    static let milesPerStep = 1.0 / 2_100

    init(day: DaySummary, history: [DaySummary], goal: Int, restWeekdays: Set<Int>, todaySteps: Int) {
        let calendar = Calendar.current
        let steps = day.steps
        let previous = history.dropLast().last
        let previousSteps = previous?.steps ?? 0
        let weekday = calendar.component(.weekday, from: day.date)
        let isRestDay = restWeekdays.contains(weekday)
        let goal = max(goal, 1)

        var tags: Set<String> = []
        if previous == nil { tags.insert("firstDay") }
        if isRestDay { tags.insert("restDay") }
        if steps >= goal {
            tags.insert("goalMet")
        } else if !isRestDay {
            tags.insert("goalMissed")
            if goal - steps <= goal / 10 { tags.insert("close") }
        }
        if previousSteps > 0 {
            let change = Double(steps - previousSteps) / Double(previousSteps)
            if change >= 0.2 { tags.insert("upBig") }
            if change <= -0.2 { tags.insert("downBig") }
        }
        let lastSeven = history.suffix(7).map(\.steps)
        let lastThirty = history.suffix(30).map(\.steps)
        if history.count >= 4, steps > 0, steps >= (lastSeven.max() ?? 0) { tags.insert("bestOfWeek") }
        if history.count >= 14, steps > 0, steps >= (lastThirty.max() ?? 0) { tags.insert("personalBest") }
        if steps >= 12_000 { tags.insert("bigDay") }
        if steps < 3_000 && !isRestDay { tags.insert("lowDay") }
        if day.lateNightSteps >= 30 { tags.insert("lateNight") }
        if day.longestStillMinutes >= 120 { tags.insert("stillLong") }
        if day.flights >= 2 { tags.insert("stairs") }

        // Streak: consecutive days at goal, ending with this day. Rest days don't break it.
        var streak = 0
        for past in history.reversed() {
            let pastWeekday = calendar.component(.weekday, from: past.date)
            if past.steps >= goal { streak += 1 }
            else if restWeekdays.contains(pastWeekday) { continue }
            else { break }
        }
        if todaySteps >= goal { streak += 1 }
        if streak >= 3 { tags.insert("streak") }

        self.tags = tags
        self.streak = streak
        self.miles = Double(steps) * Self.milesPerStep
        self.thisWeekSteps = lastSeven.reduce(0, +)
        self.lastWeekSteps = history.dropLast(7).suffix(7).map(\.steps).reduce(0, +)

        self.slots = [
            "steps": steps.formatted(),
            "prevSteps": previousSteps.formatted(),
            "change": abs(steps - previousSteps).formatted(),
            "over": max(0, steps - goal).formatted(),
            "stepsShort": max(0, goal - steps).formatted(),
            "goal": goal.formatted(),
            "streak": streak.formatted(),
            "flights": day.flights.formatted(),
            "lateSteps": day.lateNightSteps.formatted(),
            "stillHours": (day.longestStillMinutes / 60).formatted(),
            "miles": (Double(steps) * Self.milesPerStep).formatted(.number.precision(.fractionLength(1))),
            "weekday": day.date.formatted(.dateTime.weekday(.wide)),
            "prevWeekday": (previous?.date ?? day.date).formatted(.dateTime.weekday(.wide))
        ]
    }
}

// MARK: - Seeded randomness

/// SplitMix64: the same seed always gives the same sequence,
/// so a day's paper never changes when you reopen the app.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    init(date: Date, salt: UInt64 = 0) {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        let year: Int = c.year ?? 2000
        let month: Int = c.month ?? 1
        let day: Int = c.day ?? 1
        let ymd: UInt64 = UInt64(year * 10_000 + month * 100 + day)
        let multiplier: UInt64 = 0x9E37_79B9_7F4A_7C15
        self.init(seed: (ymd &* multiplier) &+ salt)
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
