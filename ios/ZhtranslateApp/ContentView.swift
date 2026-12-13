import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        TabView(selection: $appState.selectedTab) {
            TranslateView()
                .tabItem {
                    Image(systemName: "bubble.left")
                        .accessibilityLabel("翻訳")
                }
                .tag(0)

            HistoryView()
                .tabItem {
                    Image(systemName: "clock.arrow.circlepath")
                        .accessibilityLabel("履歴")
                }
                .tag(1)

            AboutView()
                .tabItem {
                    Image(systemName: "info.circle")
                        .accessibilityLabel("情報")
                }
                .tag(2)
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(HistoryStore())
        .environmentObject(AppState())
}
