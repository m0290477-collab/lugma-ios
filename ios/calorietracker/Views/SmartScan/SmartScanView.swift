import AVFoundation
import SwiftUI
import UIKit

/// Full-screen Smart Scan camera: live preview, on-device food detection, steady auto-capture.
struct SmartScanView: View {
    let onCaptured: (UIImage) -> Void
    let onMethod: (FoodLogMethod) -> Void
    let onClose: () -> Void

    @State private var model = SmartScanModel()
    @State private var shutterFlash = false
    @AppStorage("lugma.smartScan.hintSeen") private var hintSeen = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Color.black.ignoresSafeArea()
                SmartScanPreview(session: model.engine.session).ignoresSafeArea()
                SmartScanTargetOverlay(model: model, size: proxy.size, reduceMotion: reduceMotion)
                    .ignoresSafeArea()
                if let image = model.capturedImage {
                    SmartScanCapturedView(image: image)
                        .transition(.opacity.combined(with: .scale(scale: 1.04)))
                }
                Color.white.opacity(shutterFlash ? 0.85 : 0).ignoresSafeArea().allowsHitTesting(false)
                SmartScanChrome(model: model, onMethod: onMethod, onClose: onClose)
                SmartScanStatusLayer(model: model)
                if !hintSeen, model.phase == .searching || model.phase == .detected {
                    SmartScanHintCard { withAnimation { hintSeen = true } }
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
        .statusBarHidden()
        .onAppear(perform: startScan)
        .onDisappear { model.stop() }
        .onChange(of: model.flashCount) { _, _ in flashShutter() }
    }

    private func startScan() {
        model.onCapture = { image in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { onCaptured(image) }
        }
        model.start()
    }

    private func flashShutter() {
        shutterFlash = true
        withAnimation(.easeOut(duration: 0.35)) { shutterFlash = false }
    }
}

// MARK: - Preview

struct SmartScanPreview: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> SmartScanPreviewView {
        let view = SmartScanPreviewView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: SmartScanPreviewView, context: Context) {}
}

final class SmartScanPreviewView: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    var previewLayer: AVCaptureVideoPreviewLayer {
        // swiftlint:disable:next force_cast
        layer as! AVCaptureVideoPreviewLayer
    }
}

// MARK: - Target brackets + scan line

struct SmartScanTargetOverlay: View {
    let model: SmartScanModel
    let size: CGSize
    let reduceMotion: Bool

    private var target: CGRect {
        let fallbackSide = size.width * 0.72
        let fallback = CGRect(x: (size.width - fallbackSide) / 2, y: (size.height - fallbackSide) / 2 - 40,
                              width: fallbackSide, height: fallbackSide)
        guard let box = model.box else { return fallback }
        // The photo preset is 4:3, shown portrait (3:4) with aspect fill.
        let scale = max(size.width / 3, size.height / 4)
        let w = 3 * scale, h = 4 * scale
        let ox = (size.width - w) / 2, oy = (size.height - h) / 2
        var rect = CGRect(x: ox + box.minX * w, y: oy + box.minY * h, width: box.width * w, height: box.height * h)
        rect = rect.insetBy(dx: -14, dy: -14)
        let minSide: CGFloat = 140
        if rect.width < minSide { rect = rect.insetBy(dx: (rect.width - minSide) / 2, dy: 0) }
        if rect.height < minSide { rect = rect.insetBy(dx: 0, dy: (rect.height - minSide) / 2) }
        return rect.intersection(CGRect(origin: .zero, size: size).insetBy(dx: 12, dy: 60))
    }

    private var locked: Bool { model.phase == .locking || model.phase == .captured }

    var body: some View {
        let rect = target
        ZStack(alignment: .topLeading) {
            SmartScanBrackets(progress: model.lockProgress, active: model.phase != .searching)
                .frame(width: rect.width, height: rect.height)
                .offset(x: rect.minX, y: rect.minY)
            if model.phase != .captured {
                SmartScanLine(height: rect.height, animate: !reduceMotion)
                    .frame(width: rect.width - 24, height: rect.height)
                    .offset(x: rect.minX + 12, y: rect.minY)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .scaleEffect(locked && !reduceMotion ? 0.97 : 1)
        .animation(.spring(response: 0.4, dampingFraction: 0.75), value: locked)
        .allowsHitTesting(false)
    }
}

struct SmartScanBrackets: View {
    let progress: Double
    let active: Bool

    var body: some View {
        ZStack {
            BracketCorners()
                .stroke(active ? LugmaUI.saffron : Color.white.opacity(0.85),
                        style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                .shadow(color: LugmaUI.saffron.opacity(active ? 0.8 : 0), radius: 10)
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .trim(from: 0, to: progress)
                .stroke(LugmaUI.accentGradient, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .opacity(progress > 0 ? 1 : 0)
        }
        .animation(.easeInOut(duration: 0.25), value: active)
    }
}

struct BracketCorners: Shape {
    func path(in rect: CGRect) -> Path {
        let l = min(rect.width, rect.height) * 0.18
        let r: CGFloat = 22
        var p = Path()
        // top-left
        p.move(to: CGPoint(x: rect.minX, y: rect.minY + l))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
        p.addQuadCurve(to: CGPoint(x: rect.minX + r, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.minX + l, y: rect.minY))
        // top-right
        p.move(to: CGPoint(x: rect.maxX - l, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
        p.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + r), control: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + l))
        // bottom-right
        p.move(to: CGPoint(x: rect.maxX, y: rect.maxY - l))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - r))
        p.addQuadCurve(to: CGPoint(x: rect.maxX - r, y: rect.maxY), control: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.maxX - l, y: rect.maxY))
        // bottom-left
        p.move(to: CGPoint(x: rect.minX + l, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX + r, y: rect.maxY))
        p.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY - r), control: CGPoint(x: rect.minX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - l))
        return p
    }
}

struct SmartScanLine: View {
    let height: CGFloat
    let animate: Bool
    @State private var down = false

    var body: some View {
        LinearGradient(colors: [.clear, LugmaUI.saffron.opacity(0.9), .clear], startPoint: .leading, endPoint: .trailing)
            .frame(height: 3)
            .shadow(color: LugmaUI.saffron, radius: 8)
            .overlay(
                LinearGradient(colors: [LugmaUI.saffron.opacity(0.25), .clear], startPoint: .top, endPoint: .bottom)
                    .frame(height: 46)
                    .offset(y: down ? -24 : 24)
            )
            .frame(maxHeight: .infinity, alignment: .top)
            .offset(y: animate ? (down ? height - 8 : 8) : height / 2)
            .onAppear {
                guard animate else { return }
                withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) { down = true }
            }
    }
}

// MARK: - Status chip

struct SmartScanStatusLayer: View {
    let model: SmartScanModel

    private var text: String {
        switch model.phase {
        case .starting: String(localized: "Starting camera…")
        case .denied: String(localized: "Camera access is off")
        case .unavailable: String(localized: "Camera unavailable")
        case .searching: String(localized: "Point at your meal")
        case .detected, .locking:
            model.labels.isEmpty
                ? String(localized: "Food detected · hold steady")
                : String(localized: "Food detected · \(model.labels.prefix(2).joined(separator: ", "))")
        case .captured: String(localized: "Analyzing with Lugma AI…")
        }
    }

    private var isFood: Bool { model.phase == .detected || model.phase == .locking || model.phase == .captured }

    var body: some View {
        VStack {
            HStack(spacing: 8) {
                Image(systemName: isFood ? "sparkles" : "viewfinder")
                    .symbolEffect(.pulse, isActive: isFood)
                Text(text)
                    .lineLimit(1)
                    .contentTransition(.opacity)
            }
            .font(.system(.subheadline, design: .rounded, weight: .semibold))
            .foregroundStyle(isFood ? Color.black : Color.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background {
                if isFood {
                    Capsule().fill(LugmaUI.accentGradient)
                } else {
                    Capsule().fill(.ultraThinMaterial)
                }
            }
            .shadow(color: LugmaUI.saffron.opacity(isFood ? 0.5 : 0), radius: 10)
            .animation(.spring(response: 0.35, dampingFraction: 0.8), value: model.phase)
            .padding(.top, 70)
            if model.phase == .denied {
                SmartScanDeniedCard()
            }
            Spacer()
        }
        .padding(.horizontal, 20)
    }
}

struct SmartScanDeniedCard: View {
    var body: some View {
        VStack(spacing: 10) {
            Text("Allow camera access in Settings to scan meals. You can still log with photos, text or a voice note below.")
                .font(.system(.subheadline, design: .rounded))
                .multilineTextAlignment(.center)
                .foregroundStyle(.white)
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
            .buttonStyle(.borderedProminent)
            .tint(LugmaUI.saffron)
        }
        .padding(18)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .padding(.top, 40)
    }
}

// MARK: - Controls

struct SmartScanChrome: View {
    @Bindable var model: SmartScanModel
    let onMethod: (FoodLogMethod) -> Void
    let onClose: () -> Void

    var body: some View {
        VStack {
            HStack {
                SmartScanRoundButton(systemName: "xmark", label: String(localized: "Close"), action: onClose)
                Spacer()
                SmartScanAutoToggle(isOn: $model.autoCapture)
                if model.hasFlash {
                    SmartScanRoundButton(systemName: model.flashOn ? "bolt.fill" : "bolt.slash.fill",
                                         label: String(localized: "Flash"), highlighted: model.flashOn) {
                        model.flashOn.toggle()
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            Spacer()
            HStack(alignment: .center) {
                SmartScanMethodButton(systemName: "photo.on.rectangle", title: String(localized: "Photos")) { onMethod(.photos) }
                SmartScanMethodButton(systemName: "character.cursor.ibeam", title: String(localized: "Text")) { onMethod(.text) }
                Spacer(minLength: 8)
                SmartScanShutter(progress: model.lockProgress) { model.capture() }
                Spacer(minLength: 8)
                SmartScanMethodButton(systemName: "mic.fill", title: String(localized: "Voice note")) { onMethod(.voice) }
                SmartScanMethodButton(systemName: "barcode.viewfinder", title: String(localized: "Barcode")) { onMethod(.barcode) }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 30)
            .opacity(model.phase == .captured ? 0 : 1)
        }
    }
}

struct SmartScanRoundButton: View {
    let systemName: String
    let label: String
    var highlighted = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(highlighted ? Color.black : Color.white)
                .frame(width: 44, height: 44)
                .background {
                    if highlighted { Circle().fill(LugmaUI.saffron) } else { Circle().fill(.ultraThinMaterial) }
                }
        }
        .accessibilityLabel(label)
    }
}

struct SmartScanAutoToggle: View {
    @Binding var isOn: Bool

    var body: some View {
        Button {
            isOn.toggle()
            AppHaptics.selection()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: isOn ? "wand.and.stars" : "hand.tap.fill")
                Text(isOn ? String(localized: "Auto") : String(localized: "Manual"))
            }
            .font(.system(.footnote, design: .rounded, weight: .bold))
            .foregroundStyle(isOn ? Color.black : Color.white)
            .padding(.horizontal, 14)
            .frame(height: 44)
            .background {
                if isOn { Capsule().fill(LugmaUI.accentGradient) } else { Capsule().fill(.ultraThinMaterial) }
            }
        }
        .accessibilityLabel(Text("Auto capture"))
        .accessibilityValue(isOn ? Text("On") : Text("Off"))
    }
}

struct SmartScanMethodButton: View {
    let systemName: String
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: systemName)
                    .font(.system(size: 17, weight: .semibold))
                    .frame(width: 44, height: 44)
                    .background(.ultraThinMaterial, in: Circle())
                Text(title)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .foregroundStyle(.white)
            .frame(width: 58)
        }
    }
}

struct SmartScanShutter: View {
    let progress: Double
    let action: () -> Void
    @State private var pressed = false

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().stroke(Color.white.opacity(0.9), lineWidth: 5).frame(width: 82, height: 82)
                Circle().trim(from: 0, to: progress)
                    .stroke(LugmaUI.accentGradient, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: 82, height: 82)
                Circle().fill(LugmaUI.accentGradient).frame(width: 66, height: 66)
                    .shadow(color: LugmaUI.saffron.opacity(0.7), radius: 12)
                Image(systemName: "camera.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.white)
            }
        }
        .buttonStyle(SmartScanPressStyle())
        .accessibilityLabel(Text("Take photo"))
    }
}

struct SmartScanPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

// MARK: - Captured + first-run hint

struct SmartScanCapturedView: View {
    let image: UIImage
    @State private var pulse = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .stroke(LugmaUI.accentGradient, lineWidth: 3)
                    .opacity(pulse ? 1 : 0.3))
                .shadow(color: LugmaUI.saffron.opacity(0.5), radius: 24)
                .padding(24)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true)) { pulse = true }
        }
    }
}

struct SmartScanHintCard: View {
    let onDismiss: () -> Void

    var body: some View {
        VStack {
            Spacer()
            VStack(spacing: 12) {
                LugmaLoopingVideo(name: "lugma_scan_hint")
                    .frame(height: 150)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                Text("Point at your meal and hold still")
                    .font(.system(.headline, design: .rounded, weight: .bold))
                Text("Lugma spots the food and snaps it for you. Tap the shutter any time to take it yourself.")
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button(action: onDismiss) {
                    Text("Got it")
                        .font(.system(.body, design: .rounded, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .foregroundStyle(.black)
                        .background(LugmaUI.accentGradient, in: Capsule())
                }
            }
            .padding(18)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .padding(.horizontal, 16)
            .padding(.bottom, 150)
        }
    }
}
