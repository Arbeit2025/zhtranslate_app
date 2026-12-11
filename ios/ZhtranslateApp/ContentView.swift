import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            TranslateView()
                .tabItem {
                    Label("翻訳", systemImage: "character.bubble")
                }

            HistoryView()
                .tabItem {
                    Label("履歴", systemImage: "clock.arrow.circlepath")
                }

            AboutView()
                .tabItem {
                    Label("情報", systemImage: "info.circle")
                }
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(HistoryStore())
}
