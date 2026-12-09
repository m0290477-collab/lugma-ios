import CoreMotion
import Observation
import SwiftUI
import UIKit

/// Hands a Smart Scan photo (or a fallback method) to the Meals diary, which owns
/// the existing AI analysis + review sheets.
@Observable
final class SmartScanHandoff {
    static let shared = SmartScanHandoff()

    private(set) var requestID = UUID()
    private var pendingImage: UIImage?

    func send(_ image: UIImage) {
        pendingImage = image
        requestID = UUID()
    }

    var hasPending: Bool { pendingImage != nil }

    func take() -> UIImage? {
        defer { pendingImage = nil }
        return pendingImage
    }
}

/// Live state of the Smart Scan camera: detection, steadiness and auto-capture.
@Observable
final class SmartScanModel {
    enum Phase: Equatable { case starting, denied, unavailable, searching, detected, locking, captured }

    private(set) var phase: Phase = .starting
    private(set) var labels: [String] = []
    /// Normalised (top-left origin) box around the food, nil until Vision finds one.
    private(set) var box: CGRect?
    /// 0…1 while the steady-lock timer runs.
    private(set) var lockProgress: Double = 0
    private(set) var capturedImage: UIImage?
    private(set) var flashCount = 0
    var autoCapture = true
    var flashOn = false

    let engine = SmartScanEngine()
    private let motion = CMMotionManager()
    private var steady = true
    private var foodSince: Date?
    private var missCount = 0
    private let lockDuration: TimeInterval = 0.8
    var onCapture: ((UIImage) -> Void)?

    var hasFlash: Bool { engine.hasFlash }

    /// Starts the camera first (fast open), then motion and Vision.
    func start() {
        engine.onObservation = { [weak self] observation in
            MainActor.assumeIsolated { self?.handle(observation) }
        }
        engine.setPaused(false)
        engine.start { [weak self] result in
            DispatchQueue.main.async {
                guard let self else { return }
                switch result {
                case .started: if self.phase == .starting { self.phase = .searching }
                case .denied: self.phase = .denied
                case .unavailable: self.phase = .unavailable
                }
            }
        }
        startMotion()
    }

    func stop() {
        engine.setPaused(true)
        engine.stop()
        motion.stopDeviceMotionUpdates()
    }

    func resume() {
        capturedImage = nil
        phase = .searching
        lockProgress = 0
        foodSince = nil
        engine.setPaused(false)
    }

    private func startMotion() {
        guard motion.isDeviceMotionAvailable else { return }
        motion.deviceMotionUpdateInterval = 1.0 / 15.0
        motion.startDeviceMotionUpdates(to: .main) { [weak self] data, _ in
            guard let data else { return }
            let r = data.rotationRate
            let a = data.userAcceleration
            let rotation = sqrt(r.x * r.x + r.y * r.y + r.z * r.z)
            let accel = sqrt(a.x * a.x + a.y * a.y + a.z * a.z)
            let isSteady = rotation < 0.35 && accel < 0.08
            MainActor.assumeIsolated { self?.applySteadiness(isSteady) }
        }
    }

    private func applySteadiness(_ isSteady: Bool) {
        steady = isSteady
        if !isSteady {
            foodSince = nil
            if phase == .locking { phase = .detected }
        }
    }

    private func handle(_ observation: SmartScanObservation) {
        guard phase != .captured, phase != .denied, phase != .unavailable else { return }
        let isFood = observation.confidence >= 0.3
        if isFood {
            missCount = 0
            if !observation.labels.isEmpty { labels = observation.labels }
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { box = observation.box }
            updateLock()
        } else {
            missCount += 1
            if missCount >= 3 {
                foodSince = nil
                lockProgress = 0
                labels = []
                withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { box = nil }
                phase = .searching
            }
        }
    }

    private func updateLock() {
        guard steady else {
            foodSince = nil
            lockProgress = 0
            phase = .detected
            return
        }
        let now = Date()
        if foodSince == nil { foodSince = now }
        let held = now.timeIntervalSince(foodSince ?? now)
        guard autoCapture else { phase = .detected; return }
        phase = .locking
        withAnimation(.linear(duration: 0.4)) { lockProgress = min(1, held / lockDuration) }
        if held >= lockDuration { capture() }
    }

    /// Manual shutter and auto-capture both land here.
    func capture() {
        guard phase != .captured, phase != .starting, phase != .denied, phase != .unavailable else { return }
        phase = .captured
        engine.setPaused(true)
        flashCount += 1
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        engine.capturePhoto(flash: flashOn) { [weak self] image in
            DispatchQueue.main.async {
                guard let self else { return }
                guard let image else { self.resume(); return }
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { self.capturedImage = image }
                self.onCapture?(image)
            }
        }
    }
}
