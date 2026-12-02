import SwiftUI
import SwiftData

struct ContentView: View {
    @Bindable var timerVM: TimerViewModel
    @State private var selectedTab: Int = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            TimerTabView(timerVM: timerVM)
                .tabItem {
                    Label("Timer", systemImage: "timer")
                }
                .tag(0)

            StatsTabView(timerVM: timerVM)
                .tabItem {
                    Label("Stats", systemImage: "chart.bar.fill")
                }
                .tag(1)

            SubjectsTabView(timerVM: timerVM)
                .tabItem {
                    Label("Subjects", systemImage: "books.vertical.fill")
                }
                .tag(2)
        }
        .tint(AppTheme.blue)
        .background(AppTheme.background.ignoresSafeArea())
    }
}
