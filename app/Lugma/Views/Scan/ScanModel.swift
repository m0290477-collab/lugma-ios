import CoreMotion
import Observation
import SwiftUI
import UIKit

/// Live state of the smart camera: detection, steadiness and auto-capture.
@Observable
final class ScanModel {
    enum CameraState: Equatable { case starting, denied, unavailable, searching, detected, locking, captured }

    private(set) var state: CameraState = .starting
    private(set) var labels: [String] = []
    private(set) var box: CGRect?
    private(set) var lockProgress: Double = 0
    var mode: ScanMode = .food
    var autoCapture = true
    var torchOn = false {
        didSet { engine.setTorch(torchOn) }
    }

    @ObservationIgnored let engine = CameraEngine()
    @ObservationIgnored private let motion = CMMotionManager()
    @ObservationIgnored private var steady = true
    @ObservationIgnored private var foodSince: Date?
    @ObservationIgnored private var missCount = 0
    @ObservationIgnored private var lastBarcode: String?
    @ObservationIgnored var onPhoto: ((UIImage) -> Void)?
    @ObservationIgnored var onBarcode: ((String) -> Void)?
    private let lockDuration: TimeInterval = 0.9

    var hasTorch: Bool { engine.hasTorch }
    var isLive: Bool { ![CameraState.starting, CameraState.denied, CameraState.unavailable].contains(state) }

    func start() {
        #if targetEnvironment(simulator)
        // No camera in the simulator: skip the permission prompt and show the fallback.
        state = .unavailable
        return
        #else
        engine.onObservation = { [weak self] in self?.handle($0) }
        engine.onBarcode = { [weak self] in self?.handleBarcode($0) }
        engine.setPaused(false)
        engine.start { [weak self] result in
            guard let self else { return }
            switch result {
            case .started: if self.state == .starting { self.state = .searching }
            case .denied: self.state = .denied
            case .unavailable: self.state = .unavailable
            }
        }
        startMotion()
        #endif
    }

    func stop() {
        engine.setPaused(true)
        engine.stop()
        motion.stopDeviceMotionUpdates()
    }

    func resume() {
        guard state != .denied, state != .unavailable else { return }
        state = .searching
        lockProgress = 0
        foodSince = nil
        lastBarcode = nil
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
            self?.applySteadiness(rotation < 0.35 && accel < 0.08)
        }
    }

    private func applySteadiness(_ isSteady: Bool) {
        steady = isSteady
        if !isSteady {
            foodSince = nil
            if state == .locking { state = .detected; lockProgress = 0 }
        }
    }

    private func handleBarcode(_ code: String) {
        guard mode == .barcode, state != .captured, code != lastBarcode else { return }
        lastBarcode = code
        state = .captured
        engine.setPaused(true)
        Haptic.success()
        onBarcode?(code)
    }

    private func handle(_ observation: ScanObservation) {
        guard mode == .food, state != .captured, isLive else { return }
        if observation.confidence >= 0.3 {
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
                state = .searching
            }
        }
    }

    private func updateLock() {
        guard steady, autoCapture else {
            foodSince = nil
            lockProgress = 0
            state = .detected
            return
        }
        let now = Date()
        if foodSince == nil {
            foodSince = now
            Haptic.soft()
        }
        let held = now.timeIntervalSince(foodSince ?? now)
        state = .locking
        withAnimation(.linear(duration: 0.4)) { lockProgress = min(1, held / lockDuration) }
        if held >= lockDuration { capture() }
    }

    /// Manual shutter and auto-capture both land here.
    func capture() {
        guard isLive, state != .captured else { return }
        state = .captured
        engine.setPaused(true)
        Haptic.heavy()
        engine.capturePhoto { [weak self] image in
            guard let self else { return }
            guard let image else { self.resume(); return }
            self.onPhoto?(image)
        }
    }

    func modeChanged() {
        labels = []
        box = nil
        lockProgress = 0
        foodSince = nil
        if isLive { state = .searching }
    }
}
