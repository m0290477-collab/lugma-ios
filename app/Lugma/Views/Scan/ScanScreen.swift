import PhotosUI
import SwiftData
import SwiftUI

/// Full-screen scan flow: camera → analysing → review → log.
struct ScanScreen: View {
    var onLogged: (UUID) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var scan = ScanModel()
    @State private var phase: Phase = .camera
    @State private var image: UIImage?
    @State private var item: FoodItem?
    @State private var showText = false
    @State private var photoPick: PhotosPickerItem?
    @State private var task: Task<Void, Never>?

    enum Phase: Equatable {
        case camera, analyzing, review, failed(String)
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            switch phase {
            case .camera:
                cameraLayer
            case .analyzing:
                AnalyzingView(image: image, cancel: backToCamera)
                    .transition(.opacity)
            case .review:
                if let binding = Binding($item) {
                    ReviewView(item: binding, image: image, onLog: log, onRetake: backToCamera)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            case .failed(let message):
                FailureView(message: message, retry: backToCamera, typeInstead: { showText = true })
                    .transition(.opacity)
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.86), value: phase)
        .sheet(isPresented: $showText) {
            TextEntrySheet { text in analyze(text: text) }
        }
        .onChange(of: photoPick) { _, newValue in
            guard let newValue else { return }
            Task {
                if let data = try? await newValue.loadTransferable(type: Data.self),
                   let picked = ImageTools.downscaled(data: data) ?? UIImage(data: data) {
                    analyze(image: picked)
                }
                photoPick = nil
            }
        }
        .environment(\.colorScheme, .dark)
        .onAppear(perform: setUp)
        .onDisappear {
            task?.cancel()
            scan.stop()
        }
    }

    // MARK: Camera layer

    private var cameraLayer: some View {
        ZStack {
            if scan.isLive {
                CameraPreview(session: scan.engine.session).ignoresSafeArea()
            } else if Launch.demo, let sample = ImageTools.sample("sample_food") {
                Image(uiImage: sample).resizable().scaledToFill().ignoresSafeArea()
            } else {
                CameraUnavailable(state: scan.state)
            }
            Viewfinder(scan: scan, demo: Launch.demo && !scan.isLive)
            VStack {
                ScanTopBar(scan: scan, close: { dismiss() })
                Spacer()
                ScanControls(scan: scan, photoPick: $photoPick, shutter: shutter, typeIt: { showText = true },
                             sample: sampleAction)
            }
        }
    }

    /// Sample-photo buttons, only in UI tests (not in screenshot runs or real use).
    private var sampleAction: ((String) -> Void)? {
        guard Launch.uiTesting, !Launch.args.contains("--screens") else { return nil }
        return { name in useSample(name) }
    }

    private func setUp() {
        scan.onPhoto = { photo in analyze(image: photo) }
        scan.onBarcode = { code in lookup(barcode: code) }
        scan.start()
        if Launch.scene == "review" { useSample("sample_food") }
    }

    private func shutter() {
        if scan.isLive {
            scan.capture()
        } else if Launch.demo || Launch.uiTesting {
            useSample(scan.mode == .label ? "sample_label" : "sample_food")
        }
    }

    private func useSample(_ name: String) {
        guard let sample = ImageTools.sample(name) else { return }
        if name == "sample_label" { scan.mode = .label }
        analyze(image: sample)
    }

    // MARK: Analysis

    private func analyze(image picked: UIImage) {
        image = picked
        let mode = scan.mode == .barcode ? ScanMode.label : scan.mode
        run { try await AIClient.analyze(image: picked, mode: mode) }
    }

    private func analyze(text: String) {
        image = nil
        run { try await AIClient.analyze(text: text) }
    }

    private func lookup(barcode: String) {
        image = nil
        run { try await BarcodeLookup.lookup(barcode) }
    }

    private func run(_ work: @escaping () async throws -> FoodItem) {
        scan.engine.setPaused(true)
        phase = .analyzing
        task?.cancel()
        task = Task { @MainActor in
            do {
                let result = try await work()
                guard !Task.isCancelled else { return }
                Haptic.success()
                item = result
                phase = .review
            } catch {
                guard !Task.isCancelled else { return }
                Haptic.warning()
                phase = .failed((error as? AIError)?.errorDescription ?? tr("Couldn't read that clearly. Try again or type it."))
            }
        }
    }

    private func backToCamera() {
        task?.cancel()
        // Keep `item` until the review view has animated away: its binding unwraps it.
        phase = .camera
        scan.resume()
    }

    private func log() {
        guard let item else { return }
        let meal = Meal(item: item, date: Date(), photo: image.flatMap(ImageTools.thumbnail))
        context.insert(meal)
        try? context.save()
        Haptic.success()
        onLogged(meal.id)
        dismiss()
    }
}

/// Shown when the camera can't run (simulator, no permission).
struct CameraUnavailable: View {
    var state: ScanModel.CameraState

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: state == .denied ? "camera.fill.badge.ellipsis" : "camera.metering.unknown")
                .font(.system(size: 44, weight: .semibold))
                .foregroundStyle(Palette.saffronLight)
            Text(state == .denied ? tr("Camera access is off") : (state == .starting ? tr("Starting camera…") : tr("Camera not available")))
                .font(LFont.title(20)).foregroundStyle(.white)
            if state == .denied {
                Text(tr("Turn it on in Settings, or pick a photo or type your meal below."))
                    .font(LFont.body(15)).foregroundStyle(.white.opacity(0.7)).multilineTextAlignment(.center)
                Button(tr("Open Settings")) {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
                .buttonStyle(SoftButtonStyle())
            } else if state == .unavailable {
                Text(tr("Pick a photo or type your meal below."))
                    .font(LFont.body(15)).foregroundStyle(.white.opacity(0.7)).multilineTextAlignment(.center)
            }
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LinearGradient(colors: [Color(hex: 0x2A1C0E), .black], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
    }
}

struct FailureView: View {
    var message: String
    var retry: () -> Void
    var typeInstead: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Spacer()
            SamoonMark(size: 96, floating: false).opacity(0.9)
            Text(message)
                .font(LFont.title(19)).foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("scan.error")
            Spacer()
            Button(tr("Try again"), action: retry)
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("scan.retry")
            Button(tr("Type it instead"), action: typeInstead)
                .buttonStyle(SoftButtonStyle())
                .accessibilityIdentifier("scan.typeInstead")
        }
        .padding(24)
        .background(LinearGradient(colors: [Color(hex: 0x2A1C0E), .black], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
    }
}
