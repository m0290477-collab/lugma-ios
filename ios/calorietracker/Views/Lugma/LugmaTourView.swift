import SwiftUI

enum LugmaTour {
    /// Shown once to everyone on the first launch of the redesign (build 5).
    static let seenKey = "lugma.tour.v5.seen"
}

private struct LugmaTourPage: Identifiable {
    let id: Int
    let video: String
    let icon: String
    let title: String
    let message: String
}

/// Three full-screen looping videos: snap a meal, see calories, track progress.
struct LugmaTourView: View {
    let onFinish: () -> Void
    @State private var page = 0

    private var pages: [LugmaTourPage] {
        [
            LugmaTourPage(id: 0, video: "lugma_tour_1", icon: "camera.viewfinder",
                          title: String(localized: "Snap your meal"),
                          message: String(localized: "Point the camera at your plate. Lugma spots the food and takes the photo for you.")),
            LugmaTourPage(id: 1, video: "lugma_tour_2", icon: "flame.fill",
                          title: String(localized: "See the calories"),
                          message: String(localized: "Calories, protein, carbs and fat in seconds, including Iraqi and Arab dishes.")),
            LugmaTourPage(id: 2, video: "lugma_tour_3", icon: "chart.bar.fill",
                          title: String(localized: "Track your progress"),
                          message: String(localized: "Rings, trends and highlights show how your week is going."))
        ]
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            TabView(selection: $page) {
                ForEach(pages) { item in
                    LugmaLoopingVideo(name: item.video)
                        .ignoresSafeArea()
                        .tag(item.id)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .ignoresSafeArea()
            LinearGradient(colors: [.clear, .black.opacity(0.35), .black.opacity(0.9)], startPoint: .center, endPoint: .bottom)
                .ignoresSafeArea()
                .allowsHitTesting(false)
            LugmaTourOverlay(page: pages[page], index: page, count: pages.count, onNext: next, onSkip: onFinish)
        }
        .environment(\.colorScheme, .dark)
    }

    private func next() {
        AppHaptics.impact(.light)
        if page < pages.count - 1 {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { page += 1 }
        } else {
            onFinish()
        }
    }
}

private struct LugmaTourOverlay: View {
    let page: LugmaTourPage
    let index: Int
    let count: Int
    let onNext: () -> Void
    let onSkip: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                LugmaMarkBadge(size: 40)
                Text("Lugma · لقمة")
                    .font(.system(.headline, design: .rounded, weight: .heavy))
                Spacer()
                Button("Skip", action: onSkip)
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.8))
            }
            Spacer()
            LugmaIconTile(systemName: page.icon, color: LugmaUI.saffron, size: 44)
            Text(page.title)
                .font(.system(size: 36, weight: .heavy, design: .rounded))
                .id("title\(index)")
                .transition(.move(edge: .bottom).combined(with: .opacity))
            Text(page.message)
                .font(.system(.body, design: .rounded, weight: .medium))
                .foregroundStyle(.white.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
                .id("message\(index)")
                .transition(.opacity)
            HStack(spacing: 6) {
                ForEach(0..<count, id: \.self) { dot in
                    Capsule()
                        .fill(dot == index ? AnyShapeStyle(LugmaUI.accentGradient) : AnyShapeStyle(Color.white.opacity(0.35)))
                        .frame(width: dot == index ? 26 : 8, height: 8)
                }
            }
            .animation(.spring(response: 0.35, dampingFraction: 0.8), value: index)
            Button(action: onNext) {
                Text(index == count - 1 ? String(localized: "Get started") : String(localized: "Continue"))
                    .font(.system(.headline, design: .rounded, weight: .heavy))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(LugmaUI.accentGradient, in: Capsule())
                    .shadow(color: LugmaUI.saffron.opacity(0.5), radius: 14, y: 6)
            }
            .buttonStyle(LugmaPressStyle())
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 24)
        .padding(.top, 12)
        .padding(.bottom, 24)
    }
}
