import AVFoundation
import ImageIO
import SwiftUI
import UIKit
import Vision

/// What one on-device Vision pass saw in a frame.
struct ScanObservation {
    var labels: [String]
    var confidence: Float
    var box: CGRect?
}

/// Camera + on-device Vision (food detection) + barcode reader. Session work runs on `queue`,
/// Vision on `visionQueue` at ~2.5 frames a second; callbacks arrive on the main queue.
final class CameraEngine: NSObject, @unchecked Sendable, AVCaptureVideoDataOutputSampleBufferDelegate, AVCaptureMetadataOutputObjectsDelegate {
    enum StartResult { case started, denied, unavailable }

    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "com.irqus.lugma.camera")
    private let visionQueue = DispatchQueue(label: "com.irqus.lugma.vision", qos: .userInitiated)
    private let photoOutput = AVCapturePhotoOutput()
    private let videoOutput = AVCaptureVideoDataOutput()
    private let metadataOutput = AVCaptureMetadataOutput()
    private let lock = NSLock()
    private var configured = false
    private var device: AVCaptureDevice?
    private var lastAnalysis = Date.distantPast
    private var visionBusy = false
    private var paused = false
    private var photoDelegates: [Int64: PhotoDelegate] = [:]

    var onObservation: ((ScanObservation) -> Void)?
    var onBarcode: ((String) -> Void)?

    static let foodKeywords: [String] = [
        "food", "fruit", "vegetable", "dish", "meal", "bread", "baked", "burger", "sandwich", "pizza",
        "salad", "soup", "pasta", "noodle", "rice", "sushi", "dessert", "cake", "cookie", "pastry",
        "meat", "steak", "chicken", "fish", "seafood", "egg", "fries", "dumpling", "curry", "kebab",
        "taco", "burrito", "cheese", "yogurt", "cereal", "pancake", "waffle", "donut", "ice_cream",
        "chocolate", "candy", "sauce", "snack", "breakfast", "barbecue", "grill", "fried", "apple",
        "banana", "orange", "grape", "berry", "strawberry", "tomato", "potato", "carrot", "broccoli",
        "corn", "bean", "nut", "coffee", "tea", "juice", "smoothie", "beverage", "drink", "milk",
        "hummus", "falafel", "shawarma", "date", "olive", "lemon", "watermelon", "melon", "bowl",
    ]
    private static let excluded = ["truck", "store", "market", "shop", "restaurant", "sign", "court"]

    func setPaused(_ value: Bool) {
        lock.lock(); paused = value; lock.unlock()
    }

    func start(completion: @escaping (StartResult) -> Void) {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            queue.async { [self] in
                let r = startOnQueue()
                DispatchQueue.main.async { completion(r) }
            }
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [self] granted in
                guard granted else { DispatchQueue.main.async { completion(.denied) }; return }
                queue.async { [self] in
                    let r = startOnQueue()
                    DispatchQueue.main.async { completion(r) }
                }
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

    var hasTorch: Bool { device?.hasTorch ?? false }

    func setTorch(_ on: Bool) {
        queue.async { [self] in
            guard let device, device.hasTorch, (try? device.lockForConfiguration()) != nil else { return }
            device.torchMode = on ? .on : .off
            device.unlockForConfiguration()
        }
    }

    func capturePhoto(completion: @escaping (UIImage?) -> Void) {
        queue.async { [self] in
            guard session.isRunning, let connection = photoOutput.connection(with: .video) else {
                DispatchQueue.main.async { completion(nil) }
                return
            }
            if connection.isVideoRotationAngleSupported(90) { connection.videoRotationAngle = 90 }
            let settings = AVCapturePhotoSettings()
            let id = settings.uniqueID
            let delegate = PhotoDelegate { [weak self] image in
                self?.queue.async { self?.photoDelegates[id] = nil }
                DispatchQueue.main.async { completion(image) }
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
        if session.canAddOutput(metadataOutput) {
            session.addOutput(metadataOutput)
            metadataOutput.setMetadataObjectsDelegate(self, queue: DispatchQueue.main)
            let wanted: [AVMetadataObject.ObjectType] = [.ean13, .ean8, .upce, .code128]
            metadataOutput.metadataObjectTypes = wanted.filter { metadataOutput.availableMetadataObjectTypes.contains($0) }
        }
        session.commitConfiguration()
        if (try? camera.lockForConfiguration()) != nil {
            if camera.isFocusModeSupported(.continuousAutoFocus) { camera.focusMode = .continuousAutoFocus }
            if camera.isExposureModeSupported(.continuousAutoExposure) { camera.exposureMode = .continuousAutoExposure }
            camera.unlockForConfiguration()
        }
        device = camera
        configured = true
    }

    // MARK: Barcodes

    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
        guard let code = (metadataObjects.first as? AVMetadataMachineReadableCodeObject)?.stringValue else { return }
        onBarcode?(code)
    }

    // MARK: Vision

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        let now = Date()
        lock.lock()
        let skip = paused || visionBusy || now.timeIntervalSince(lastAnalysis) < 0.4
        if !skip {
            visionBusy = true
            lastAnalysis = now
        }
        lock.unlock()
        guard !skip, let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let observation = analyze(pixelBuffer)
        lock.lock(); visionBusy = false; lock.unlock()
        DispatchQueue.main.async { [weak self] in self?.onObservation?(observation) }
    }

    private func analyze(_ pixelBuffer: CVPixelBuffer) -> ScanObservation {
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
            if item.confidence >= 0.2, labels.count < 3, !["food", "dish", "meal"].contains(id) {
                labels.append(id.replacingOccurrences(of: "_", with: " "))
            }
        }
        var box: CGRect?
        if let salient = saliency.results?.first?.salientObjects?.max(by: {
            $0.boundingBox.width * $0.boundingBox.height < $1.boundingBox.width * $1.boundingBox.height
        }) {
            let b = salient.boundingBox
            box = CGRect(x: b.minX, y: 1 - b.maxY, width: b.width, height: b.height)
        }
        return ScanObservation(labels: labels, confidence: best, box: box)
    }
}

final class PhotoDelegate: NSObject, AVCapturePhotoCaptureDelegate, @unchecked Sendable {
    private let completion: (UIImage?) -> Void
    private var delivered = false

    init(completion: @escaping (UIImage?) -> Void) {
        self.completion = completion
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        guard !delivered else { return }
        delivered = true
        guard error == nil, let data = photo.fileDataRepresentation() else {
            completion(nil)
            return
        }
        completion(ImageTools.downscaled(data: data) ?? UIImage(data: data))
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings, error: Error?) {
        if !delivered {
            delivered = true
            completion(nil)
        }
    }
}

/// Live camera preview.
struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        view.backgroundColor = .black
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {}
}
