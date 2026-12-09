import SwiftUI

extension EnvironmentValues {
    @Entry var voiceAssistantAnimationActive = false
}

struct VoiceMascotPose {
    let bob: Double
    let tilt: Double
    let blink: Double
    let mouth: Double
    let stretch: Double

    static func sample(mode: LiveOrbMode, time: Double, level: Double, animated: Bool, phase: Double = 0) -> Self {
        guard animated else { return Self(bob: 0, tilt: 0, blink: 0, mouth: 0, stretch: 0) }
        let level = level.isFinite ? min(max(level, 0), 1) : 0
        let time = time + phase
        let cycle = time.truncatingRemainder(dividingBy: 4.7)
        let blink = max(pulse(cycle, start: 4.16, duration: 0.28),
                        0.85 * pulse(cycle, start: 4.45, duration: 0.20))
        let sway = sin(time * 2.1)
        let breath = 0.016 * sway
        switch mode {
        case .idle:
            let beat = time.truncatingRemainder(dividingBy: 5.2)
            let hop = pulse(beat, start: 0.44, duration: 0.68)
            let squash = pulse(beat, start: 0.20, duration: 0.24) + pulse(beat, start: 1.07, duration: 0.26)
            return Self(bob: 0.012 * sway - 0.042 * hop, tilt: 1.8 * sway + 2.0 * hop,
                        blink: blink, mouth: 0, stretch: breath + 0.044 * hop - 0.046 * squash)
        case .listening:
            let nod = pulse(time.truncatingRemainder(dividingBy: 3.4), start: 0.3, duration: 0.55)
            return Self(bob: 0.008 * sway - 0.014 - 0.022 * level + 0.017 * nod,
                        tilt: -3.6 + sway - 2.1 * level + 2.4 * nod, blink: blink,
                        mouth: 0, stretch: breath + 0.025 * level - 0.021 * nod)
        case .thinking:
            let ponder = sin(time * 2.4)
            return Self(bob: -0.008 - 0.014 * ponder, tilt: 5.5 * ponder,
                        blink: blink, mouth: 0, stretch: -0.012 - breath)
        case .speaking:
            let mouth = max(0, (level - 0.16) / 0.84)
            return Self(bob: 0.009 * sway - 0.034 * mouth, tilt: (2.0 + mouth) * sway,
                        blink: blink, mouth: mouth, stretch: breath + 0.052 * mouth)
        }
    }

    private static func pulse(_ time: Double, start: Double, duration: Double) -> Double {
        let fraction = (time - start) / duration
        guard fraction > 0, fraction < 1 else { return 0 }
        let wave = sin(.pi * fraction)
        return wave * wave
    }
}

/// Lugma's voice mark: the round khubz on a teal disc with a soft ring that
/// breathes while idle, follows the voice level while talking, and turns while
/// thinking. Replaces the inherited character sprites and the shader orb.
struct VoiceMascotView: View {
    var mode: LiveOrbMode
    var profile = VoiceMascotProfile()
    var level: () -> Double = { 0 }
    var compact = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.voiceAssistantAnimationActive) private var animationActive
    @State private var time = 0.0

    private var animated: Bool { !reduceMotion && animationActive }

    var body: some View {
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height)
            let raw = animated ? level() : 0
            let voice = raw.isFinite ? min(max(raw, 0), 1) : 0
            let breath = animated ? (sin(time * 1.8) + 1) / 2 : 0
            let ringScale = Self.ringScale(mode: mode, voice: voice, breath: breath)
            ZStack {
                Circle()
                    .fill(LugmaVoiceMarkStyle.teal.opacity(0.18))
                    .scaleEffect(ringScale)
                Circle()
                    .trim(from: 0, to: mode == .thinking ? 0.7 : 1)
                    .stroke(LugmaVoiceMarkStyle.saffron.opacity(mode == .idle ? 0.55 : 0.9),
                            style: StrokeStyle(lineWidth: max(2, side * 0.035), lineCap: .round))
                    .rotationEffect(.degrees(mode == .thinking ? time * 220 : -90))
                    .scaleEffect(ringScale * 0.98)
                Circle()
                    .fill(LinearGradient(colors: [LugmaVoiceMarkStyle.teal, LugmaVoiceMarkStyle.tealLight],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                    .scaleEffect(0.74)
                    .shadow(color: LugmaVoiceMarkStyle.teal.opacity(0.35), radius: side * 0.06, y: side * 0.03)
                Image("LugmaBread")
                    .resizable()
                    .scaledToFit()
                    .frame(width: side * 0.46, height: side * 0.46)
                    .scaleEffect(mode == .speaking ? 1 + 0.06 * voice : 1)
            }
            .frame(width: side, height: side)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .task(id: animated) {
            guard animated else { return }
            let start = ProcessInfo.processInfo.systemUptime
            while !Task.isCancelled {
                time = ProcessInfo.processInfo.systemUptime - start
                do { try await Task.sleep(for: .milliseconds(compact && mode == .idle ? 80 : 40)) }
                catch { return }
            }
        }
        .accessibilityHidden(true)
    }

    private static func ringScale(mode: LiveOrbMode, voice: Double, breath: Double) -> Double {
        switch mode {
        case .idle: return 0.86 + 0.05 * breath
        case .listening, .speaking: return 0.88 + 0.12 * voice
        case .thinking: return 0.9
        }
    }
}

enum LugmaVoiceMarkStyle {
    static let teal = Color(hex: 0x0E8C7A)
    static let tealLight = Color(hex: 0x2DBE9E)
    static let saffron = Color(hex: 0xF2A93B)
}
