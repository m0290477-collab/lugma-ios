import PhotosUI
import SwiftUI

/// Corner brackets that snap around the detected food, with the lock ring and hint.
struct Viewfinder: View {
    var scan: ScanModel
    var demo: Bool

    var body: some View {
        GeometryReader { geo in
            let frame = targetFrame(in: geo.size)
            ZStack {
                Brackets()
                    .stroke(color, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
                    .frame(width: frame.width, height: frame.height)
                    .position(x: frame.midX, y: frame.midY)
                    .shadow(color: color.opacity(0.6), radius: 10)
                    .animation(.spring(response: 0.4, dampingFraction: 0.8), value: frame)
                if scan.state == .locking {
                    Circle()
                        .trim(from: 0, to: scan.lockProgress)
                        .stroke(Palette.saffronLight, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .frame(width: 64, height: 64)
                        .position(x: frame.midX, y: frame.midY)
                }
                hint
                    .position(x: geo.size.width / 2, y: max(frame.minY - 34, 120))
            }
        }
        .allowsHitTesting(false)
    }

    private var color: Color {
        switch scan.state {
        case .detected, .locking, .captured: Palette.saffronLight
        default: .white.opacity(0.85)
        }
    }

    private func targetFrame(in size: CGSize) -> CGRect {
        switch scan.mode {
        case .barcode:
            let w = size.width * 0.78
            return CGRect(x: (size.width - w) / 2, y: size.height * 0.4, width: w, height: w * 0.45)
        case .label:
            let w = size.width * 0.74
            return CGRect(x: (size.width - w) / 2, y: size.height * 0.22, width: w, height: w * 1.3)
        case .food:
            if let box = scan.box, scan.state != .searching {
                let r = CGRect(x: box.minX * size.width, y: box.minY * size.height,
                               width: box.width * size.width, height: box.height * size.height)
                return r.insetBy(dx: -14, dy: -14).intersection(CGRect(origin: .zero, size: size).insetBy(dx: 16, dy: 100))
            }
            let w = size.width * 0.76
            return CGRect(x: (size.width - w) / 2, y: size.height * 0.26, width: w, height: w)
        }
    }

    private var hintText: String {
        if demo { return tr("Food found · hold still") }
        switch scan.mode {
        case .label: return tr("Fit the nutrition label in the frame")
        case .barcode: return tr("Point at the barcode")
        case .food:
            switch scan.state {
            case .searching: return tr("Point at your meal")
            case .detected: return scan.autoCapture ? tr("Hold still") : tr("Food found · tap the shutter")
            case .locking: return tr("Hold still")
            case .captured: return tr("Got it")
            default: return tr("Point at your meal")
            }
        }
    }

    private var hint: some View {
        Text(hintText)
            .font(LFont.body(15))
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .background(Capsule().fill(.black.opacity(0.45)))
            .background(.ultraThinMaterial, in: Capsule())
            .animation(.easeInOut(duration: 0.2), value: hintText)
            .accessibilityIdentifier("scan.hint")
    }
}

struct Brackets: Shape {
    func path(in rect: CGRect) -> Path {
        let l = min(rect.width, rect.height) * 0.18
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY + l)); p.addLine(to: CGPoint(x: rect.minX, y: rect.minY)); p.addLine(to: CGPoint(x: rect.minX + l, y: rect.minY))
        p.move(to: CGPoint(x: rect.maxX - l, y: rect.minY)); p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY)); p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + l))
        p.move(to: CGPoint(x: rect.maxX, y: rect.maxY - l)); p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY)); p.addLine(to: CGPoint(x: rect.maxX - l, y: rect.maxY))
        p.move(to: CGPoint(x: rect.minX + l, y: rect.maxY)); p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY)); p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - l))
        return p
    }
}

struct ScanTopBar: View {
    @Bindable var scan: ScanModel
    var close: () -> Void

    var body: some View {
        HStack {
            glassButton("xmark", id: "scan.close", label: tr("Close"), action: close)
            Spacer()
            if scan.mode == .food {
                Button {
                    Haptic.select()
                    scan.autoCapture.toggle()
                } label: {
                    Label(scan.autoCapture ? tr("Auto") : tr("Manual"), systemImage: scan.autoCapture ? "sparkles" : "hand.tap")
                        .font(LFont.caption(14))
                        .foregroundStyle(scan.autoCapture ? Palette.saffronLight : .white)
                        .padding(.horizontal, 14)
                        .frame(height: 40)
                        .background(.ultraThinMaterial, in: Capsule())
                }
                .accessibilityIdentifier("scan.auto")
            }
            Spacer()
            if scan.isLive && scan.hasTorch {
                glassButton(scan.torchOn ? "flashlight.on.fill" : "flashlight.off.fill", id: "scan.torch", label: tr("Light")) {
                    scan.torchOn.toggle()
                }
            } else {
                Color.clear.frame(width: 44, height: 44)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 6)
    }

    private func glassButton(_ symbol: String, id: String, label: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptic.tap()
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(.ultraThinMaterial, in: Circle())
        }
        .accessibilityIdentifier(id)
        .accessibilityLabel(label)
    }
}

struct ScanControls: View {
    @Bindable var scan: ScanModel
    @Binding var photoPick: PhotosPickerItem?
    var shutter: () -> Void
    var typeIt: () -> Void
    var sample: ((String) -> Void)?

    var body: some View {
        VStack(spacing: 18) {
            if let sample {
                HStack(spacing: 10) {
                    Button("Sample meal") { sample("sample_food") }
                        .buttonStyle(SoftButtonStyle())
                        .accessibilityIdentifier("scan.sampleFood")
                    Button("Sample label") { sample("sample_label") }
                        .buttonStyle(SoftButtonStyle())
                        .accessibilityIdentifier("scan.sampleLabel")
                }
            }
            modePicker
            HStack {
                PhotosPicker(selection: $photoPick, matching: .images) {
                    sideButton("photo.on.rectangle.angled", tr("Photos"))
                }
                .accessibilityIdentifier("scan.photos")
                Spacer()
                shutterButton
                Spacer()
                Button(action: { Haptic.tap(); typeIt() }) {
                    sideButton("character.cursor.ibeam", tr("Type"))
                }
                .accessibilityIdentifier("scan.type")
            }
            .padding(.horizontal, 34)
        }
        .padding(.bottom, 18)
        .padding(.top, 20)
        .background(LinearGradient(colors: [.clear, .black.opacity(0.65)], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
    }

    private var modePicker: some View {
        HStack(spacing: 6) {
            ForEach(ScanMode.allCases) { m in
                Button {
                    Haptic.select()
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { scan.mode = m }
                    scan.modeChanged()
                } label: {
                    Label(m.title, systemImage: m.symbol)
                        .font(LFont.caption(13))
                        .foregroundStyle(scan.mode == m ? Color(hex: 0x2A1704) : .white)
                        .padding(.horizontal, 14)
                        .frame(height: 36)
                        .background(Capsule().fill(scan.mode == m ? AnyShapeStyle(Palette.saffronGradient) : AnyShapeStyle(Color.white.opacity(0.12))))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("scan.mode.\(m.rawValue)")
            }
        }
        .padding(4)
        .background(.ultraThinMaterial, in: Capsule())
    }

    private var shutterButton: some View {
        Button(action: shutter) {
            ZStack {
                Circle().strokeBorder(.white, lineWidth: 5).frame(width: 80, height: 80)
                Circle().fill(Palette.saffronGradient).frame(width: 64, height: 64)
                Image(systemName: scan.mode == .barcode ? "barcode" : "camera.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(Color(hex: 0x2A1704))
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("scan.shutter")
        .accessibilityLabel(tr("Take photo"))
        .disabled(scan.mode == .barcode && scan.isLive)
        .opacity(scan.mode == .barcode && scan.isLive ? 0.5 : 1)
    }

    private func sideButton(_ symbol: String, _ title: String) -> some View {
        VStack(spacing: 5) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .semibold))
                .frame(width: 52, height: 52)
                .background(.ultraThinMaterial, in: Circle())
            Text(title).font(LFont.caption(12))
        }
        .foregroundStyle(.white)
    }
}

/// Photo frozen with a saffron scan sweep while the AI works.
struct AnalyzingView: View {
    var image: UIImage?
    var cancel: () -> Void
    @State private var sweep = false
    @State private var tipIndex = 0
    private let tips = ["Reading the plate…", "Matching home portions…", "Counting calories…"]

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image).resizable().scaledToFill().ignoresSafeArea()
                    .overlay(Color.black.opacity(0.35).ignoresSafeArea())
                    .blur(radius: 2)
            } else {
                LinearGradient(colors: [Color(hex: 0x2A1C0E), .black], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            }
            GeometryReader { geo in
                LinearGradient(colors: [.clear, Palette.saffronLight.opacity(0.55), .clear], startPoint: .top, endPoint: .bottom)
                    .frame(height: 140)
                    .offset(y: sweep ? geo.size.height : -140)
                    .blendMode(.screen)
            }
            .ignoresSafeArea()
            VStack(spacing: 16) {
                Spacer()
                SamoonMark(size: 92)
                Text(tr(tips[tipIndex]))
                    .font(LFont.title(20)).foregroundStyle(.white)
                    .contentTransition(.opacity)
                    .accessibilityIdentifier("scan.analyzing")
                Spacer()
                Button(tr("Cancel"), action: cancel)
                    .buttonStyle(SoftButtonStyle())
                    .environment(\.colorScheme, .dark)
                    .accessibilityIdentifier("scan.cancel")
            }
            .padding(.bottom, 30)
        }
        .onAppear {
            guard Motion.loops else { return }
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) { sweep = true }
        }
        .task {
            while !Task.isCancelled && Motion.loops {
                try? await Task.sleep(nanoseconds: 1_100_000_000)
                withAnimation { tipIndex = (tipIndex + 1) % tips.count }
            }
        }
    }
}

/// Type a meal in Arabic, Iraqi dialect or English.
struct TextEntrySheet: View {
    var onSubmit: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @FocusState private var focused: Bool

    private let suggestions: [(String, String)] = [
        ("دولمة", "Dolma"), ("تشريب", "Tashreeb"), ("كبة حلب", "Kubba"), ("صمونتين", "2 samoon"),
        ("تمن ومرك", "Timman w marag"), ("برياني", "Biryani"), ("قيمر وعسل", "Geymar & honey"),
        ("فلافل", "Falafel"), ("شاورما دجاج", "Chicken shawarma"), ("استكان چاي", "Iraqi tea"),
    ]

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 18) {
                Text(tr("What did you eat?")).font(LFont.display(26)).foregroundStyle(Palette.ink)
                TextField(tr("e.g. half a plate of dolma and a laban"), text: $text, axis: .vertical)
                    .font(LFont.body(18))
                    .lineLimit(2...5)
                    .padding(16)
                    .background(RoundedRectangle(cornerRadius: 18).fill(Palette.chip))
                    .focused($focused)
                    .accessibilityIdentifier("text.field")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(suggestions.indices, id: \.self) { i in
                            let title = L10n.language == .ar ? suggestions[i].0 : suggestions[i].1
                            ChoiceChip(title: title, selected: false) {
                                text = text.isEmpty ? title : text + " + " + title
                            }
                        }
                    }
                }
                Spacer()
                Button {
                    let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !value.isEmpty else { return }
                    dismiss()
                    onSubmit(value)
                } label: {
                    Label(tr("Count calories"), systemImage: "sparkles")
                }
                .buttonStyle(PrimaryButtonStyle(enabled: !text.trimmingCharacters(in: .whitespaces).isEmpty))
                .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
                .accessibilityIdentifier("text.submit")
            }
            .padding(22)
            .background(Palette.canvas.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(tr("Cancel")) { dismiss() }.accessibilityIdentifier("text.cancel")
                }
            }
        }
        .presentationDetents([.medium, .large])
        .onAppear { focused = true }
    }
}
