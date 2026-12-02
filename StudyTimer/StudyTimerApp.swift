import SwiftUI
import SwiftData
import UIKit

@main
struct StudyTimerApp: App {
    @State private var timerVM = TimerViewModel()

    let container: ModelContainer

    init() {
        do {
            let schema = Schema([Subject.self, StudySession.self])
            let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
            container = try ModelContainer(for: schema, configurations: [config])
            DefaultSubjects.seedIfNeeded(context: container.mainContext)
        } catch {
            fatalError("Failed to initialize SwiftData ModelContainer: \(error)")
        }

        // Configure sleek OLED dark tab bar appearance
        let tabAppearance = UITabBarAppearance()
        tabAppearance.configureWithDefaultBackground()
        tabAppearance.backgroundColor = UIColor(red: 13/255, green: 16/255, blue: 24/255, alpha: 0.94)
        tabAppearance.shadowColor = UIColor(red: 30/255, green: 35/255, blue: 50/255, alpha: 1.0)
        UITabBar.appearance().standardAppearance = tabAppearance
        UITabBar.appearance().scrollEdgeAppearance = tabAppearance
    }

    var body: some Scene {
        WindowGroup {
            ContentView(timerVM: timerVM)
                .preferredColorScheme(.dark)
        }
        .modelContainer(container)
    }
}
