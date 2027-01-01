import SwiftUI

struct HistoryView: View {
    @EnvironmentObject private var historyStore: HistoryStore
    @EnvironmentObject private var appState: AppState
    @State private var showingClearConfirmation = false
    @State private var searchText = ""
    @State private var favoritesOnly = false

    private var filteredEntries: [HistoryEntry] {
        historyStore.entries.filter { entry in
            if favoritesOnly && !entry.isFavorite {
                return false
            }
            if searchText.isEmpty {
                return true
            }
            return entry.sourceText.localizedCaseInsensitiveContains(searchText)
                || entry.translation.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if historyStore.entries.isEmpty {
                    ContentUnavailableView(
                        "履歴がありません",
                        systemImage: "clock.arrow.circlepath",
                        description: Text("翻訳すると、ここに履歴が残ります。")
                    )
                } else if filteredEntries.isEmpty {
                    ContentUnavailableView(
                        "見つかりません",
                        systemImage: "magnifyingglass",
                        description: Text("検索条件に合う履歴がありません。")
                    )
                } else {
                    List {
                        ForEach(filteredEntries) { entry in
                            NavigationLink {
                                HistoryDetailView(entry: entry)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 6) {
                                        if entry.isFavorite {
                                            Image(systemName: "star.fill")
                                                .font(.caption)
                                                .foregroundStyle(.yellow)
                                        }
                                        Text(entry.translation)
                                            .lineLimit(2)
                                    }
                                    Text("\(entry.sourceSummary) → \(entry.targetLabel)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    Text(entry.date, format: .dateTime.month().day().hour().minute())
                                        .font(.caption2)
                                        .foregroundStyle(.tertiary)
                                }
                            }
                            .swipeActions(edge: .leading) {
                                Button {
                                    historyStore.toggleFavorite(entry)
                                } label: {
                                    Label(
                                        entry.isFavorite ? "お気に入り解除" : "お気に入り",
                                        systemImage: entry.isFavorite ? "star.slash" : "star"
                                    )
                                }
                                .tint(.yellow)
                            }
                        }
                        .onDelete { offsets in
                            for index in offsets {
                                historyStore.remove(filteredEntries[index])
                            }
                        }
                    }
                }
            }
            .navigationTitle("履歴")
            .searchable(text: $searchText, prompt: "原文・訳文で検索")
            .toolbar {
                if !historyStore.entries.isEmpty {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            favoritesOnly.toggle()
                        } label: {
                            Label(
                                "お気に入りのみ",
                                systemImage: favoritesOnly ? "star.fill" : "star"
                            )
                            .foregroundStyle(favoritesOnly ? .yellow : .primary)
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("全て削除", role: .destructive) {
                            showingClearConfirmation = true
                        }
                    }
                }
            }
            .confirmationDialog(
                "履歴を全て削除しますか？",
                isPresented: $showingClearConfirmation,
                titleVisibility: .visible
            ) {
                Button("削除する", role: .destructive) {
                    historyStore.removeAll()
                }
                Button("キャンセル", role: .cancel) {}
            } message: {
                Text("この操作は取り消せません。")
            }
        }
    }
}

struct HistoryDetailView: View {
    let entry: HistoryEntry

    @EnvironmentObject private var historyStore: HistoryStore
    @EnvironmentObject private var appState: AppState
    @StateObject private var speechPlayer = SpeechPlayer()
    @AppStorage("showPinyin") private var showPinyin = true
    @State private var copied = false

    private var currentEntry: HistoryEntry {
        historyStore.entries.first { $0.id == entry.id } ?? entry
    }

    var body: some View {
        Form {
            Section {
                Text(entry.sourceText)
                    .textSelection(.enabled)
                Button {
                    appState.sendToTranslate(entry.sourceText)
                } label: {
                    Label("この原文で翻訳する", systemImage: "arrow.uturn.backward")
                }
                .buttonStyle(.plain)
            } header: {
                Text("原文")
            }

            Section {
                Text(entry.translation)
                    .textSelection(.enabled)
                if showPinyin {
                    Text(PinyinHelper.pinyin(for: entry.translation))
                        .textSelection(.enabled)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                HStack(spacing: 28) {
                    Button {
                        UIPasteboard.general.string = entry.translation
                        copied = true
                    } label: {
                        Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(copied ? "コピーしました" : "訳文をコピー")

                    Button {
                        if speechPlayer.isSpeaking {
                            speechPlayer.stop()
                        } else {
                            speechPlayer.speak(
                                entry.translation,
                                language: SpeechPlayer.voiceLanguage(forTargetLabel: entry.targetLabel)
                            )
                        }
                    } label: {
                        Image(systemName: speechPlayer.isSpeaking ? "stop.circle" : "speaker.wave.2")
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(speechPlayer.isSpeaking ? "停止" : "読み上げ")

                    ShareLink(item: entry.translation) {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("共有")
                }
                .font(.body)

                if let bilingualFileURL = BilingualHTMLExporter.fileURL(
                    pairs: BilingualHTMLExporter.pairs(for: entry),
                    sourceLabel: entry.sourceSummary,
                    targetLabel: entry.targetLabel,
                    status: entry.status,
                    notes: entry.checkMessages,
                    date: entry.date
                ) {
                    ShareLink(item: bilingualFileURL) {
                        Label("二言語HTMLを保存", systemImage: "doc.richtext")
                    }
                }

                if let analysisFileURL = AnalysisJSONExporter.fileURL(
                    json: AnalysisJSONExporter.json(for: entry)
                ) {
                    ShareLink(item: analysisFileURL) {
                        Label("分析JSONを保存", systemImage: "curlybraces")
                    }
                }
            } header: {
                Text("訳文")
            }

            if !entry.backtranslation.isEmpty {
                Section {
                    Text(entry.backtranslation)
                        .textSelection(.enabled)
                } header: {
                    Text("逆翻訳")
                }
            }

            if !entry.checkMessages.isEmpty {
                Section {
                    ForEach(entry.checkMessages, id: \.self) { message in
                        Label(message, systemImage: "exclamationmark.circle")
                            .font(.callout)
                            .foregroundStyle(.orange)
                    }
                } header: {
                    Text("文書チェック")
                }
            }

            Section {
                LabeledContent("翻訳日時") {
                    Text(entry.date, format: .dateTime.year().month().day().hour().minute())
                }
                LabeledContent("文体") {
                    Text(entry.styleLabel)
                }
            }
        }
        .navigationTitle("履歴の詳細")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    historyStore.toggleFavorite(entry)
                } label: {
                    Image(systemName: currentEntry.isFavorite ? "star.fill" : "star")
                        .foregroundStyle(currentEntry.isFavorite ? .yellow : .primary)
                }
            }
        }
    }
}

#Preview {
    HistoryView()
        .environmentObject(HistoryStore())
        .environmentObject(AppState())
}
