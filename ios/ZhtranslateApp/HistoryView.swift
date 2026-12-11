import SwiftUI

struct HistoryView: View {
    @EnvironmentObject private var historyStore: HistoryStore
    @State private var showingClearConfirmation = false

    var body: some View {
        NavigationStack {
            Group {
                if historyStore.entries.isEmpty {
                    ContentUnavailableView(
                        "履歴がありません",
                        systemImage: "clock.arrow.circlepath",
                        description: Text("翻訳すると、ここに履歴が残ります。")
                    )
                } else {
                    List {
                        ForEach(historyStore.entries) { entry in
                            NavigationLink {
                                HistoryDetailView(entry: entry)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(entry.translation)
                                        .lineLimit(2)
                                    Text("\(entry.sourceSummary) → \(entry.targetLabel)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    Text(entry.date, format: .dateTime.month().day().hour().minute())
                                        .font(.caption2)
                                        .foregroundStyle(.tertiary)
                                }
                            }
                        }
                        .onDelete { offsets in
                            for index in offsets {
                                historyStore.remove(historyStore.entries[index])
                            }
                        }
                    }
                }
            }
            .navigationTitle("履歴")
            .toolbar {
                if !historyStore.entries.isEmpty {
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
    @State private var copied = false

    var body: some View {
        Form {
            Section {
                Text(entry.sourceText)
                    .textSelection(.enabled)
            } header: {
                Text("原文")
            } footer: {
                Text("入力言語：\(entry.sourceSummary)")
            }

            Section {
                Text(entry.translation)
                    .textSelection(.enabled)
                Button {
                    UIPasteboard.general.string = entry.translation
                    copied = true
                } label: {
                    Label(copied ? "コピーしました" : "訳文をコピー", systemImage: copied ? "checkmark" : "doc.on.doc")
                }
            } header: {
                Text("訳文")
            } footer: {
                Text("出力：\(entry.targetLabel)／文体：\(entry.styleLabel)")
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
                        Label(message, systemImage: "info.circle")
                            .font(.callout)
                    }
                } header: {
                    Text("チェック")
                }
            }

            Section {
                LabeledContent("翻訳日時") {
                    Text(entry.date, format: .dateTime.year().month().day().hour().minute())
                }
            }
        }
        .navigationTitle("履歴の詳細")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    HistoryView()
        .environmentObject(HistoryStore())
}
