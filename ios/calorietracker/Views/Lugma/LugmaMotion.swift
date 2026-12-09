import AVFoundation
import CoreMotion
import SwiftUI
import UIKit

// MARK: - Looping muted video

/// Plays a bundled MP4 muted on a loop (AVPlayerLooper). Shows nothing if the file is missing.
struct LugmaLoopingVideo: UIViewRepresentable {
    let name: String

    func makeUIView(context: Context) -> LugmaLoopingVideoView {
        let view = LugmaLoopingVideoView()
        view.load(name: name)
        return view
    }

    func updateUIView(_ uiView: LugmaLoopingVideoView, context: Context) {}

    static func dismantleUIView(_ uiView: LugmaLoopingVideoView, coordinator: ()) {
        uiView.stop()
    }
}

final class LugmaLoopingVideoView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    private var player: AVQueuePlayer?
    private var looper: AVPlayerLooper?

    private var playerLayer: AVPlayerLayer? { layer as? AVPlayerLayer }

    func load(name: String) {
        backgroundColor = .clear
        guard let url = Bundle.main.url(forResource: name, withExtension: "mp4") else { return }
        let item = AVPlayerItem(url: url)
        let queue = AVQueuePlayer()
        queue.isMuted = true
        queue.preventsDisplaySleepDuringVideoPlayback = false
        looper = AVPlayerLooper(player: queue, templateItem: item)
        playerLayer?.player = queue
        playerLayer?.videoGravity = .resizeAspectFill
        player = queue
        queue.play()
    }

    func stop() {
        player?.pause()
        looper = nil
        player = nil
    }
}

// MARK: - Tilt (CoreMotion parallax)

/// Device tilt for a subtle parallax on hero cards. Off when Reduce Motion is on.
@Observable
final class LugmaTilt {
    /// One motion manager for the whole app.
    static let shared = LugmaTilt()
    private(set) var x: Double = 0
    private(set) var y: Double = 0
    private let manager = CMMotionManager()
    private var users = 0

    func start() {
        users += 1
        guard users == 1, manager.isDeviceMotionAvailable else { return }
        manager.deviceMotionUpdateInterval = 1.0 / 30.0
        manager.startDeviceMotionUpdates(to: .main) { [weak self] data, _ in
            guard let data else { return }
            let roll = max(-0.5, min(0.5, data.attitude.roll))
            let pitch = max(-0.5, min(0.5, data.attitude.pitch - 0.6))
            MainActor.assumeIsolated { self?.apply(roll: roll, pitch: pitch) }
        }
    }

    private func apply(roll: Double, pitch: Double) {
        x = x * 0.8 + roll * 0.2
        y = y * 0.8 + pitch * 0.2
    }

    func stop() {
        users = max(0, users - 1)
        if users == 0 { manager.stopDeviceMotionUpdates() }
    }
}

struct LugmaTiltModifier: ViewModifier {
    let tilt: LugmaTilt
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .rotation3DEffect(.degrees(reduceMotion ? 0 : tilt.y * 10), axis: (x: 1, y: 0, z: 0), perspective: 0.6)
            .rotation3DEffect(.degrees(reduceMotion ? 0 : -tilt.x * 10), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
            .onAppear { if !reduceMotion { tilt.start() } }
            .onDisappear { tilt.stop() }
    }
}

extension View {
    func lugmaTilt(_ tilt: LugmaTilt = .shared) -> some View {
        modifier(LugmaTiltModifier(tilt: tilt))
    }
}

// MARK: - Count-up number

/// A number that rolls up from zero when it appears and rolls to new values.
struct LugmaCountUpText: View {
    let value: Double
    var decimals: Int = 0
    var font: Font = .system(size: 34, weight: .heavy, design: .rounded)
    var color: Color = .primary
    @State private var shown: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Text(LugmaUI.number(shown, decimals: decimals))
            .font(font)
            .foregroundStyle(color)
            .monospacedDigit()
            .contentTransition(.numericText(value: shown))
            .onAppear { roll(to: value) }
            .onChange(of: value) { _, newValue in roll(to: newValue) }
    }

    private func roll(to target: Double) {
        if reduceMotion { shown = target; return }
        withAnimation(.spring(response: 0.9, dampingFraction: 0.9)) { shown = target }
    }
}

// MARK: - Rings

struct LugmaRingSpec: Identifiable {
    let id: String
    let progress: Double
    let color: Color
}

/// Concentric activity-style rings with a spring fill on appear and a glow.
struct LugmaRings: View {
    let rings: [LugmaRingSpec]
    var lineWidth: CGFloat = 16
    var gap: CGFloat = 4
    @State private var filled = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            ForEach(Array(rings.enumerated()), id: \.element.id) { index, ring in
                LugmaRing(progress: filled ? ring.progress : 0, color: ring.color, lineWidth: lineWidth, glow: scheme == .dark)
                    .padding(CGFloat(index) * (lineWidth + gap))
            }
        }
        .onAppear {
            if reduceMotion { filled = true; return }
            withAnimation(.spring(response: 1.1, dampingFraction: 0.75).delay(0.1)) { filled = true }
        }
    }
}

struct LugmaRing: View {
    let progress: Double
    let color: Color
    let lineWidth: CGFloat
    let glow: Bool

    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.18), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.001, min(progress, 1)))
                .stroke(AngularGradient(colors: [color.opacity(0.75), color], center: .center),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: color.opacity(glow ? 0.8 : 0.3), radius: glow ? 8 : 3)
            if progress > 1 {
                Circle()
                    .trim(from: 0, to: min(progress - 1, 1))
                    .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: .black.opacity(0.35), radius: 3)
            }
        }
    }
}

// MARK: - Zoom transition (iOS 18+), plain push before

struct LugmaZoomSource: ViewModifier {
    let id: String
    let namespace: Namespace.ID

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.matchedTransitionSource(id: id, in: namespace)
        } else {
            content
        }
    }
}

struct LugmaZoomDestination: ViewModifier {
    let id: String
    let namespace: Namespace.ID

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.navigationTransition(.zoom(sourceID: id, in: namespace))
        } else {
            content
        }
    }
}

// MARK: - Press feedback

struct LugmaPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}
