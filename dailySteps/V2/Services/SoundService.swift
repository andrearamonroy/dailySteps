//
//  SoundService.swift
//  dailySteps v2
//
//  Short paper-and-ink sounds, synthesized in code so there are no audio files to manage.
//  They are placeholders with the right timing; swap in a sound designer's files later
//  by replacing `render(_:)` with buffers loaded from the bundle.
//
//  Sounds use the .ambient audio session, so they mix with the user's music
//  and stay silent when the ring/silent switch is on.
//

import AVFoundation
import UIKit

final class SoundService {
    static let shared = SoundService()

    enum Effect: CaseIterable {
        case tick     // buttons
        case rustle   // page changes, links: a soft two-note chime
        case stamp    // votes, applause, approvals
        case send     // sending a dispatch or tip: swoosh + bell
        case press    // logging a workout: printing-press ka-chunk
    }

    /// Stored in the App Group so the widget and settings agree.
    static let enabledKey = "v2.soundEnabled"

    var isEnabled: Bool {
        get { defaults.object(forKey: Self.enabledKey) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Self.enabledKey) }
    }

    private let defaults = UserDefaults(suiteName: "group.com.andrearamonroy.dailySteps") ?? .standard
    private let engine = AVAudioEngine()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    private var players: [AVAudioPlayerNode] = []
    private var nextPlayer = 0
    private var buffers: [Effect: AVAudioPCMBuffer] = [:]
    private var isReady = false
    private let queue = DispatchQueue(label: "dailysteps.sound", qos: .userInteractive)

    private init() {}

    func play(_ effect: Effect) {
        guard isEnabled else { return }
        queue.async { [weak self] in
            guard let self else { return }
            self.prepareIfNeeded()
            guard self.isReady, let buffer = self.buffers[effect] else { return }
            let player = self.players[self.nextPlayer]
            self.nextPlayer = (self.nextPlayer + 1) % self.players.count
            player.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
            if !player.isPlaying { player.play() }
        }
    }

    /// Builds the engine and every buffer on first use (about 20 ms).
    private func prepareIfNeeded() {
        guard !isReady else {
            if !engine.isRunning { try? engine.start() }
            return
        }
        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            print("Sound session error: \(error)")
        }
        for _ in 0..<4 {
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            players.append(player)
        }
        for effect in Effect.allCases {
            buffers[effect] = render(effect)
        }
        do {
            try engine.start()
            isReady = true
        } catch {
            print("Sound engine error: \(error)")
        }
    }

    // MARK: - Synthesis

    private func render(_ effect: Effect) -> AVAudioPCMBuffer? {
        var synth = Synth(sampleRate: format.sampleRate)
        switch effect {
        case .tick:
            synth.noise(at: 0, duration: 0.03, filter: .bandPass, from: 3200, to: 2400, volume: 0.35, q: 2)
            synth.tone(at: 0, duration: 0.03, from: 1800, to: 900, volume: 0.06, wave: .square)
        case .rustle:
            // "Little chime": two gentle bell notes (E6, then A6), with a short fade-in so it never clicks.
            synth.tone(at: 0, duration: 0.30, from: 1318.5, to: 1316, volume: 0.2, attack: 0.004)
            synth.tone(at: 0.07, duration: 0.34, from: 1760, to: 1757, volume: 0.16, attack: 0.004)
        case .stamp:
            synth.tone(at: 0, duration: 0.14, from: 140, to: 55, volume: 0.5)
            synth.noise(at: 0, duration: 0.06, filter: .lowPass, from: 900, to: 300, volume: 0.4, q: 1)
        case .send:
            synth.noise(at: 0, duration: 0.25, filter: .bandPass, from: 600, to: 3500, volume: 0.18, q: 1.5)
            synth.tone(at: 0.22, duration: 0.5, from: 1568, to: 1560, volume: 0.12)
            synth.tone(at: 0.22, duration: 0.5, from: 2093, to: 2090, volume: 0.06)
        case .press:
            synth.tone(at: 0, duration: 0.12, from: 120, to: 60, volume: 0.45)
            synth.noise(at: 0, duration: 0.05, filter: .lowPass, from: 1200, to: 400, volume: 0.35, q: 1)
            synth.tone(at: 0.11, duration: 0.14, from: 100, to: 50, volume: 0.45)
            synth.noise(at: 0.11, duration: 0.07, filter: .bandPass, from: 2500, to: 1500, volume: 0.3, q: 2)
        }
        return synth.buffer(format: format)
    }
}

// MARK: - A tiny synthesizer

/// Mixes noise bursts and tones with exponential pitch sweeps and decays,
/// the same recipe the web mockup used.
private struct Synth {
    enum Filter { case lowPass, highPass, bandPass }
    enum Wave { case sine, square }

    let sampleRate: Double
    private(set) var samples: [Float] = []

    init(sampleRate: Double) { self.sampleRate = sampleRate }

    private mutating func ensure(_ count: Int) {
        if samples.count < count { samples.append(contentsOf: repeatElement(0, count: count - samples.count)) }
    }

    mutating func tone(at start: Double, duration: Double, from f0: Double, to f1: Double, volume: Double,
                       wave: Wave = .sine, attack: Double = 0) {
        let first = Int(start * sampleRate), count = Int(duration * sampleRate)
        ensure(first + count)
        var phase = 0.0
        for i in 0..<count {
            let t = Double(i) / Double(count)
            let freq = f0 * pow(f1 / f0, t)
            phase += 2 * .pi * freq / sampleRate
            let raw = sin(phase)
            let value = wave == .square ? (raw >= 0 ? 1.0 : -1.0) : raw
            let fadeIn = attack > 0 ? min(1, Double(i) / (attack * sampleRate)) : 1
            let gain = fadeIn * volume * pow(0.001 / volume, t)
            samples[first + i] += Float(value * gain)
        }
    }

    mutating func noise(at start: Double, duration: Double, filter: Filter, from f0: Double, to f1: Double, volume: Double, q: Double) {
        let first = Int(start * sampleRate), count = Int(duration * sampleRate)
        ensure(first + count)
        var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0
        for i in 0..<count {
            let t = Double(i) / Double(count)
            let freq = f0 * pow(f1 / f0, t)
            let c = Self.coefficients(filter, freq: freq, q: q, sampleRate: sampleRate)
            let x0 = Double.random(in: -1...1)
            let y0 = c.b0 * x0 + c.b1 * x1 + c.b2 * x2 - c.a1 * y1 - c.a2 * y2
            x2 = x1; x1 = x0; y2 = y1; y1 = y0
            let gain = volume * pow(0.001 / volume, t)
            samples[first + i] += Float(y0 * gain)
        }
    }

    func buffer(format: AVAudioFormat) -> AVAudioPCMBuffer? {
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)),
              let channel = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        for i in 0..<samples.count { channel[i] = max(-1, min(1, samples[i])) }
        return buffer
    }

    /// Biquad coefficients from the RBJ Audio EQ Cookbook, normalized by a0.
    private static func coefficients(_ filter: Filter, freq: Double, q: Double, sampleRate: Double)
        -> (b0: Double, b1: Double, b2: Double, a1: Double, a2: Double) {
        let w0 = 2 * Double.pi * min(freq, sampleRate * 0.45) / sampleRate
        let alpha = sin(w0) / (2 * q), cosw = cos(w0)
        var b0 = 0.0, b1 = 0.0, b2 = 0.0
        switch filter {
        case .lowPass:  b0 = (1 - cosw) / 2; b1 = 1 - cosw; b2 = (1 - cosw) / 2
        case .highPass: b0 = (1 + cosw) / 2; b1 = -(1 + cosw); b2 = (1 + cosw) / 2
        case .bandPass: b0 = alpha; b1 = 0; b2 = -alpha
        }
        let a0 = 1 + alpha, a1 = -2 * cosw, a2 = 1 - alpha
        return (b0 / a0, b1 / a0, b2 / a0, a1 / a0, a2 / a0)
    }
}

// MARK: - Haptics

enum Haptics {
    static func tap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
    static func stamp() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }
    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}
