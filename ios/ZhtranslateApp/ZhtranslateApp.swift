import SwiftUI

@main
struct ZhtranslateApp: App {
    @StateObject private var historyStore = HistoryStore()
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(historyStore)
                .environmentObject(appState)
        }
    }
}
