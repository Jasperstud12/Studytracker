import SwiftUI
import UIKit

@main
struct StudyTimerApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var storage: StorageManager
    @State private var timerVM: TimerViewModel
    @State private var syncManager: SyncManager

    init() {
        let manager = StorageManager()
        _storage = State(initialValue: manager)
        _timerVM = State(initialValue: TimerViewModel(storage: manager))
        _syncManager = State(initialValue: SyncManager(storage: manager))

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
            ContentView(storage: storage, timerVM: timerVM, syncManager: syncManager)
                .preferredColorScheme(.dark)
                .task {
                    if syncManager.isConnected {
                        await syncManager.syncNow(pushAfterMerge: true)
                    }
                }
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active && syncManager.isConnected {
                        Task {
                            await syncManager.syncNow(pushAfterMerge: true)
                        }
                    }
                }
        }
    }
}
