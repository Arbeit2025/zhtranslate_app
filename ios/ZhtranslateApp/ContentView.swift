import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        TabView(selection: $appState.selectedTab) {
            TranslateView()
                .tabItem {
                    Label("翻訳", systemImage: "character.bubble")
                }
                .tag(0)

            HistoryView()
                .tabItem {
                    Label("履歴", systemImage: "clock.arrow.circlepath")
                }
                .tag(1)

            AboutView()
                .tabItem {
                    Label("情報", systemImage: "info.circle")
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
