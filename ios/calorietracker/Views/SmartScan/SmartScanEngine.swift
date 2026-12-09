import AVFoundation
import UIKit
import Vision

/// What one on-device Vision pass saw in a camera frame.
nonisolated struct SmartScanObservation: Sendable {
    /// Food-related labels, best first (Vision identifiers, e.g. "rice", "bread").
    var labels: [String]
    /// Highest food confidence 0…1.
    var confidence: Float
    /// Salient object, normalised, top-left origin, portrait image space.
    var box: CGRect?
}

/// Camera + Vision engine for the Smart Scan tab. Runs entirely off the main thread:
/// the session on `queue`, Vision on `visionQueue` at ~2.5 frames per second.
nonisolated final class SmartScanEngine: NSObject, @unchecked Sendable, AVCaptureVideoDataOutputSampleBufferDelegate {
    enum StartResult: Sendable { case started, denied, unavailable }

    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "com.irqus.lugma.smartscan.session")
    private let visionQueue = DispatchQueue(label: "com.irqus.lugma.smartscan.vision", qos: .userInitiated)
    private let photoOutput = AVCapturePhotoOutput()
    private let videoOutput = AVCaptureVideoDataOutput()
    private let lock = NSLock()
    private var configured = false
    private var device: AVCaptureDevice?
    private var lastAnalysis = Date.distantPast
    private var visionBusy = false
    private var paused = false
    private var photoDelegates: [Int64: SmartScanPhotoDelegate] = [:]

    /// Called on the main queue with each Vision result.
    var onObservation: (@Sendable (SmartScanObservation) -> Void)?

    /// Minimum seconds between Vision passes (~2.5 per second).
    private let analysisInterval: TimeInterval = 0.4

    static let foodKeywords: [String] = [
        "food", "fruit", "vegetable", "dish", "meal", "bread", "baked", "burger", "sandwich", "pizza",
        "salad", "soup", "pasta", "noodle", "rice", "sushi", "dessert", "cake", "cookie", "pastry",
        "meat", "steak", "chicken", "fish", "seafood", "egg", "fries", "dumpling", "curry", "kebab",
        "taco", "burrito", "cheese", "yogurt", "cereal", "pancake", "waffle", "donut", "ice_cream",
        "chocolate", "candy", "sauce", "snack", "breakfast", "barbecue", "grill", "fried", "apple",
        "banana", "orange", "grape", "berry", "strawberry", "tomato", "potato", "carrot", "broccoli",
        "corn", "bean", "nut", "coffee", "tea", "juice", "smoothie", "beverage", "drink", "milk",
        "hummus", "falafel", "shawarma", "date", "olive", "lemon", "watermelon", "melon", "bowl"
    ]
    private static let excluded = ["truck", "store", "market", "shop", "restaurant", "sign", "court"]

    func setPaused(_ value: Bool) {
        lock.withLock { paused = value }
    }

    func start(completion: @escaping @Sendable (StartResult) -> Void) {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            queue.async { [self] in completion(startOnQueue()) }
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [self] granted in
                guard granted else { completion(.denied); return }
                queue.async { [self] in completion(startOnQueue()) }
            }
        default:
            completion(.denied)
        }
    }

    func stop() {
        queue.async { [self] in
            if session.isRunning { session.stopRunning() }
        }
    }

    var hasFlash: Bool { device?.hasFlash ?? false }

    func capturePhoto(flash: Bool, completion: @escaping @Sendable (UIImage?) -> Void) {
        queue.async { [self] in
            guard session.isRunning, let connection = photoOutput.connection(with: .video) else {
                completion(nil)
                return
            }
            if connection.isVideoRotationAngleSupported(90) { connection.videoRotationAngle = 90 }
            let settings = AVCapturePhotoSettings()
            if flash, photoOutput.supportedFlashModes.contains(.on) { settings.flashMode = .on }
            let id = settings.uniqueID
            let delegate = SmartScanPhotoDelegate { [weak self] image in
                self?.queue.async { self?.photoDelegates[id] = nil }
                completion(image)
            }
            photoDelegates[id] = delegate
            photoOutput.capturePhoto(with: settings, delegate: delegate)
        }
    }

    // MARK: Session

    private func startOnQueue() -> StartResult {
        if !configured { configure() }
        guard configured else { return .unavailable }
        if !session.isRunning { session.startRunning() }
        return session.isRunning ? .started : .unavailable
    }

    private func configure() {
        session.beginConfiguration()
        if session.canSetSessionPreset(.photo) { session.sessionPreset = .photo }
        guard let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: camera),
              session.canAddInput(input) else {
            session.commitConfiguration()
            return
        }
        session.addInput(input)
        if session.canAddOutput(photoOutput) { session.addOutput(photoOutput) }
        videoOutput.alwaysDiscardsLateVideoFrames = true
        videoOutput.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange]
        videoOutput.setSampleBufferDelegate(self, queue: visionQueue)
        if session.canAddOutput(videoOutput) { session.addOutput(videoOutput) }
        session.commitConfiguration()
        if (try? camera.lockForConfiguration()) != nil {
            if camera.isFocusModeSupported(.continuousAutoFocus) { camera.focusMode = .continuousAutoFocus }
            if camera.isExposureModeSupported(.continuousAutoExposure) { camera.exposureMode = .continuousAutoExposure }
            camera.unlockForConfiguration()
        }
        device = camera
        configured = true
    }

    // MARK: Vision

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        let now = Date()
        let skip: Bool = lock.withLock {
            if paused || visionBusy || now.timeIntervalSince(lastAnalysis) < analysisInterval { return true }
            visionBusy = true
            lastAnalysis = now
            return false
        }
        guard !skip, let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let observation = analyze(pixelBuffer)
        lock.withLock { visionBusy = false }
        let callback = onObservation
        DispatchQueue.main.async { callback?(observation) }
    }

    private func analyze(_ pixelBuffer: CVPixelBuffer) -> SmartScanObservation {
        let classify = VNClassifyImageRequest()
        let saliency = VNGenerateObjectnessBasedSaliencyImageRequest()
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .right, options: [:])
        try? handler.perform([classify, saliency])

        var labels: [String] = []
        var best: Float = 0
        for item in (classify.results ?? []) where item.confidence >= 0.12 {
            let id = item.identifier.lowercased()
            guard Self.foodKeywords.contains(where: { id.contains($0) }),
                  !Self.excluded.contains(where: { id.contains($0) }) else { continue }
            best = max(best, item.confidence)
            if item.confidence >= 0.2, labels.count < 4, !["food", "dish", "meal"].contains(id) {
                labels.append(id.replacingOccurrences(of: "_", with: " "))
            }
        }
        var box: CGRect?
        if let salient = saliency.results?.first?.salientObjects?.max(by: { $0.boundingBox.area < $1.boundingBox.area }) {
            let b = salient.boundingBox
            box = CGRect(x: b.minX, y: 1 - b.maxY, width: b.width, height: b.height)
        }
        return SmartScanObservation(labels: labels, confidence: best, box: box)
    }
}

nonisolated private extension CGRect {
    var area: CGFloat { width * height }
}

/// Resizes a photo so its long side is at most `maxSide` before upload.
nonisolated enum SmartScanImage {
    static func downscaled(_ image: UIImage, maxSide: CGFloat = 1600) -> UIImage {
        let size = image.size
        let longest = max(size.width, size.height)
        guard longest > maxSide, longest > 0 else { return image }
        let scale = maxSide / longest
        let target = CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
    }
}

nonisolated final class SmartScanPhotoDelegate: NSObject, AVCapturePhotoCaptureDelegate, @unchecked Sendable {
    private let completion: @Sendable (UIImage?) -> Void
    private var delivered = false

    init(completion: @escaping @Sendable (UIImage?) -> Void) {
        self.completion = completion
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        guard !delivered else { return }
        delivered = true
        guard error == nil, let data = photo.fileDataRepresentation(), let image = UIImage(data: data) else {
            completion(nil)
            return
        }
        completion(SmartScanImage.downscaled(image))
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings, error: Error?) {
        if !delivered {
            delivered = true
            completion(nil)
        }
    }
}
