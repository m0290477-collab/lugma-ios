import SwiftData
import SwiftUI
import UIKit

@main
struct LugmaApp: App {
    @State private var model = AppModel()
    private let container: ModelContainer

    init() {
        let schema = Schema([Meal.self, WeightEntry.self, WaterDay.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: Launch.uiTesting)
        do {
            container = try ModelContainer(for: schema, configurations: [config])
        } catch {
            // Never crash on a bad store: fall back to memory so the app still opens.
            container = try! ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)])
        }
        if Launch.uiTesting {
            UIView.setAnimationsEnabled(!Launch.args.contains("--no-animations"))
        }
        if Launch.demo {
            DemoData.seed(into: container.mainContext)
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .modelContainer(container)
        }
    }
}
