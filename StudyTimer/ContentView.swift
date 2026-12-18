import SwiftUI

struct ContentView: View {
    @Bindable var storage: StorageManager
    @Bindable var timerVM: TimerViewModel
    @Bindable var syncManager: SyncManager
    @State private var selectedTab: Int = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            TimerTabView(storage: storage, timerVM: timerVM)
                .tabItem {
                    Label("Timer", systemImage: "timer")
                }
                .tag(0)

            TopicsTabView(storage: storage)
                .tabItem {
                    Label("Topics", systemImage: "checklist")
                }
                .tag(1)

            StatsTabView(storage: storage, timerVM: timerVM)
                .tabItem {
                    Label("Stats", systemImage: "chart.bar.fill")
                }
                .tag(2)

            SubjectsTabView(storage: storage, timerVM: timerVM, syncManager: syncManager)
                .tabItem {
                    Label("Subjects", systemImage: "books.vertical.fill")
                }
                .tag(3)
        }
        .tint(AppTheme.blue)
        .background(AppTheme.background.ignoresSafeArea())
    }
}
