import SwiftUI

// Lugma build 6: premium onboarding. Dark saffron canvas, floating 3D samoon, animated rings,
// glass cards, staggered entrances, haptics. Keep each body small.

/// Full-screen backdrop behind every onboarding page. The welcome page plays the food video.
struct OnboardingBackdrop: View {
    let showsVideo: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drift = false

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x1C130B), Color(hex: 0x0D0907), Color(hex: 0x060403)],
                           startPoint: .top, endPoint: .bottom)
            if showsVideo {
                LugmaLoopingVideo(name: "lugma_tour_1")
                    .opacity(0.55)
                    .transition(.opacity)
            }
            OnboardingGlowBlobs(drift: drift)
            OnboardingOrbitRings(animate: !reduceMotion)
                .frame(width: 420, height: 420)
                .offset(x: 150, y: -300)
                .opacity(showsVideo ? 0.35 : 0.55)
            LinearGradient(colors: [.clear, Color.black.opacity(showsVideo ? 0.75 : 0.35)], startPoint: .center, endPoint: .bottom)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 6).repeatForever(autoreverses: true)) { drift = true }
        }
    }
}

private struct OnboardingGlowBlobs: View {
    let drift: Bool

    var body: some View {
        ZStack {
            Circle().fill(LugmaUI.saffron.opacity(0.35))
                .frame(width: 360, height: 360)
                .blur(radius: 90)
                .offset(x: drift ? -90 : -40, y: drift ? -260 : -200)
            Circle().fill(LugmaUI.amber.opacity(0.28))
                .frame(width: 300, height: 300)
                .blur(radius: 100)
                .offset(x: drift ? 120 : 70, y: drift ? 260 : 320)
            Circle().fill(LugmaUI.teal.opacity(0.12))
                .frame(width: 240, height: 240)
                .blur(radius: 90)
                .offset(x: drift ? 140 : 100, y: drift ? -40 : 20)
        }
    }
}

/// Three faint rings slowly turning (calories / protein / water colours).
struct OnboardingOrbitRings: View {
    let animate: Bool
    @State private var spin = false

    var body: some View {
        ZStack {
            ForEach(0..<3, id: \.self) { index in
                let color = [LugmaUI.saffron, LugmaUI.teal, LugmaUI.coral][index]
                Circle()
                    .trim(from: 0, to: 0.72 - Double(index) * 0.12)
                    .stroke(color.opacity(0.6), style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(spin ? 360 * (index.isMultiple(of: 2) ? 1 : -1) : 0))
                    .padding(CGFloat(index) * 26)
            }
        }
        .onAppear {
            guard animate else { return }
            withAnimation(.linear(duration: 40).repeatForever(autoreverses: false)) { spin = true }
        }
    }
}

/// The 3D samoon, floating with a glowing saffron halo and a slow tilt.
struct OnboardingSamoonHero: View {
    var size: CGFloat = 170
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var float = false

    var body: some View {
        ZStack {
            Circle()
                .fill(RadialGradient(colors: [LugmaUI.saffron.opacity(0.55), .clear], center: .center, startRadius: 4, endRadius: size * 0.75))
                .frame(width: size * 1.6, height: size * 1.6)
                .scaleEffect(float ? 1.06 : 0.94)
            LugmaRings(rings: [
                LugmaRingSpec(id: "c", progress: 0.78, color: LugmaUI.saffron),
                LugmaRingSpec(id: "p", progress: 0.62, color: LugmaUI.teal),
                LugmaRingSpec(id: "w", progress: 0.48, color: LugmaUI.coral)
            ], lineWidth: 9, gap: 4)
            .frame(width: size * 1.25, height: size * 1.25)
            .opacity(0.9)
            Image("LugmaBread")
                .resizable()
                .scaledToFit()
                .frame(width: size * 0.72, height: size * 0.72)
                .shadow(color: .black.opacity(0.5), radius: 14, y: 12)
                .offset(y: float ? -8 : 6)
                .rotationEffect(.degrees(float ? -4 : 4))
        }
        .lugmaTilt()
        .accessibilityHidden(true)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) { float = true }
        }
    }
}

/// Staggered entrance: slide up + fade, `order` × 70 ms after appearing.
struct OnboardingEntrance: ViewModifier {
    let order: Int
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 22)
            .scaleEffect(shown || reduceMotion ? 1 : 0.97)
            .onAppear {
                withAnimation(.spring(response: 0.55, dampingFraction: 0.82).delay(Double(order) * 0.07)) { shown = true }
            }
    }
}

extension View {
    func onboardingEntrance(_ order: Int) -> some View {
        modifier(OnboardingEntrance(order: order))
    }
}

/// Bold title with a saffron gradient, step counter and subtitle.
struct OnboardingStepHeader: View {
    let title: String
    let subtitle: String
    let step: Int
    let total: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if step > 0 {
                Text(String(localized: "STEP \(step) OF \(total)"))
                    .font(.system(.caption, design: .rounded, weight: .heavy))
                    .tracking(1.5)
                    .foregroundStyle(LugmaUI.saffron)
                    .onboardingEntrance(0)
            }
            Text(title)
                .font(.system(size: 32, weight: .black, design: .rounded))
                .foregroundStyle(LinearGradient(colors: [.white, LugmaUI.honey], startPoint: .topLeading, endPoint: .bottomTrailing))
                .fixedSize(horizontal: false, vertical: true)
                .onboardingEntrance(1)
            if !subtitle.isEmpty {
                Text(subtitle)
                    .font(.system(.callout, design: .rounded, weight: .medium))
                    .foregroundStyle(.white.opacity(0.7))
                    .onboardingEntrance(2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 24)
        .padding(.top, 20)
    }
}

/// Glass choice card with icon tile, glow and check when selected.
struct OnboardingChoiceCard: View {
    let icon: String
    let title: String
    let subtitle: String?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button {
            AppHaptics.selection()
            action()
        } label: {
            HStack(spacing: 14) {
                LugmaIconTile(systemName: icon, color: isSelected ? LugmaUI.saffron : Color(hex: 0x5A4632), size: 42)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(.headline, design: .rounded, weight: .bold))
                        .foregroundStyle(.white)
                    if let subtitle {
                        Text(subtitle)
                            .font(.system(.caption, design: .rounded))
                            .foregroundStyle(.white.opacity(0.65))
                    }
                }
                Spacer()
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(isSelected ? LugmaUI.saffron : Color.white.opacity(0.25))
                    .symbolEffect(.bounce, value: isSelected)
            }
            .padding(16)
            .background(OnboardingGlassBackground(selected: isSelected))
            .scaleEffect(isSelected ? 1.02 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isSelected)
        }
        .buttonStyle(LugmaPressStyle())
        .onboardingEntrance(3)
    }
}

struct OnboardingGlassBackground: View {
    var selected = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        shape.fill(.ultraThinMaterial)
            .overlay(shape.fill(Color(hex: 0x2A1D12).opacity(selected ? 0.55 : 0.45)))
            .overlay(shape.strokeBorder(
                selected
                    ? AnyShapeStyle(LugmaUI.accentGradient)
                    : AnyShapeStyle(Color.white.opacity(0.1)),
                lineWidth: selected ? 2 : 1))
            .shadow(color: LugmaUI.saffron.opacity(selected ? 0.45 : 0), radius: 16, y: 6)
    }
}

/// Saffron gradient capsule for Continue / Get Started.
struct OnboardingPrimaryLabel: View {
    let title: String
    @State private var shine = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Text(title)
            .font(.system(.headline, design: .rounded, weight: .heavy))
            .foregroundStyle(Color(hex: 0x2A1606))
            .frame(maxWidth: .infinity)
            .frame(height: 58)
            .background {
                Capsule().fill(LugmaUI.accentGradient)
                    .overlay(
                        LinearGradient(colors: [.clear, .white.opacity(0.45), .clear], startPoint: .leading, endPoint: .trailing)
                            .frame(width: 90)
                            .offset(x: shine ? 260 : -260)
                            .clipShape(Capsule())
                    )
                    .clipShape(Capsule())
            }
            .shadow(color: LugmaUI.saffron.opacity(0.55), radius: 18, y: 8)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: false).delay(0.6)) { shine = true }
            }
    }
}

/// Progress bar with the samoon riding the saffron fill.
struct OnboardingProgressBar: View {
    let progress: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.12))
                Capsule().fill(LugmaUI.accentGradient)
                    .frame(width: max(12, geo.size.width * progress))
                    .shadow(color: LugmaUI.saffron.opacity(0.7), radius: 6)
                Image("LugmaBread")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 26, height: 26)
                    .shadow(color: LugmaUI.saffron.opacity(0.8), radius: 6)
                    .offset(x: max(0, geo.size.width * progress - 13), y: 0)
            }
            .frame(height: 8)
            .frame(maxHeight: .infinity)
            .animation(.spring(response: 0.5, dampingFraction: 0.8), value: progress)
        }
        .frame(height: 28)
        .accessibilityHidden(true)
    }
}

/// Glass round back button.
struct OnboardingBackButton: View {
    let action: () -> Void

    var body: some View {
        Button {
            AppHaptics.impact(.light)
            action()
        } label: {
            Image(systemName: "chevron.backward")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
        }
        .accessibilityLabel(Text("Back"))
    }
}

// MARK: - Welcome

struct OnboardingWelcomeHero: View {
    let onStart: () -> Void
    let onReturning: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                LugmaMarkBadge(size: 36)
                Text(verbatim: "Lugma · لقمة")
                    .font(.system(.headline, design: .rounded, weight: .heavy))
                    .foregroundStyle(.white)
                Spacer()
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .onboardingEntrance(0)
            Spacer(minLength: 8)
            OnboardingSamoonHero(size: 160)
                .onboardingEntrance(1)
            Spacer(minLength: 8)
            OnboardingWelcomeCopy()
            OnboardingFeatureChips()
                .padding(.top, 18)
                .onboardingEntrance(5)
            VStack(spacing: 8) {
                Button {
                    AppHaptics.impact(.medium)
                    onStart()
                } label: {
                    OnboardingPrimaryLabel(title: String(localized: "Start my plan"))
                }
                .buttonStyle(LugmaPressStyle())
                Button(action: onReturning) {
                    Text("Used Lugma before?")
                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                        .foregroundStyle(LugmaUI.honey)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 24)
            .padding(.top, 22)
            .padding(.bottom, 20)
            .onboardingEntrance(6)
        }
    }
}

private struct OnboardingWelcomeCopy: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Every bite,")
                .font(.system(size: 42, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .onboardingEntrance(2)
            Text("counted for you.")
                .font(.system(size: 42, weight: .black, design: .rounded))
                .foregroundStyle(LugmaUI.accentGradient)
                .onboardingEntrance(3)
            Text("Point your camera at any meal — Iraqi favourites included — and Lugma spots it, snaps it and fills in the calories.")
                .font(.system(.callout, design: .rounded, weight: .medium))
                .foregroundStyle(.white.opacity(0.75))
                .fixedSize(horizontal: false, vertical: true)
                .onboardingEntrance(4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 24)
        .minimumScaleFactor(0.8)
    }
}

/// Horizontal glass chips instead of a tile grid.
private struct OnboardingFeatureChips: View {
    private var items: [(String, String)] {
        [("camera.viewfinder", String(localized: "Auto-detect camera")),
         ("doc.text.magnifyingglass", String(localized: "Reads labels")),
         ("chart.bar.fill", String(localized: "Rings & trends")),
         ("sparkles", String(localized: "AI coach"))]
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(items, id: \.0) { item in
                    HStack(spacing: 6) {
                        Image(systemName: item.0).foregroundStyle(LugmaUI.saffron)
                        Text(item.1).foregroundStyle(.white)
                    }
                    .font(.system(.footnote, design: .rounded, weight: .bold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
                }
            }
            .padding(.horizontal, 24)
        }
    }
}
