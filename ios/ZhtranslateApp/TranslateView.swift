import SwiftUI

struct TranslateView: View {
    @EnvironmentObject private var historyStore: HistoryStore

    @State private var inputText = ""
    @AppStorage("sourceCode") private var sourceCode = "auto"
    @AppStorage("targetCode") private var targetCode = "cn"
    @AppStorage("styleCode") private var styleCode = "formal"
    @State private var glossaryText = ""
    @AppStorage("backtranslationEnabled") private var backtranslationEnabled = true

    @State private var isLoading = false
    @State private var result: TranslateResponse?
    @State private var errorMessage: String?
    @State private var errorIsBusy = false
    @State private var copied = false

    private let service = TranslationService()
    private let maxCharacters = 20_000

    var body: some View {
        NavigationStack {
            Form {
                inputSection
                settingsSection
                actionSection
                if let errorMessage {
                    errorSection(message: errorMessage)
                }
                if let result {
                    resultSection(result: result)
                }
            }
            .navigationTitle("中国語翻訳")
        }
    }

    // MARK: - 入力

    private var inputSection: some View {
        Section {
            TextEditor(text: $inputText)
                .frame(minHeight: 140)
            HStack {
                Spacer()
                Text("\(inputText.count) / \(maxCharacters)字")
                    .font(.caption)
                    .foregroundStyle(inputText.count > maxCharacters ? .red : .secondary)
            }
        } header: {
            Text("原文")
        } footer: {
            Text("翻訳したい文章を入力してください。")
        }
    }

    private var settingsSection: some View {
        Section {
            Picker("入力言語", selection: $sourceCode) {
                ForEach(TranslationOptions.sources) { option in
                    Text(option.label).tag(option.code)
                }
            }
            Picker("出力形式", selection: $targetCode) {
                ForEach(TranslationOptions.targets) { option in
                    Text(option.label).tag(option.code)
                }
            }
            Picker("文体", selection: $styleCode) {
                ForEach(TranslationOptions.styles) { option in
                    Text(option.label).tag(option.code)
                }
            }
            Toggle("逆翻訳で確認する", isOn: $backtranslationEnabled)
            DisclosureGroup("用語集（任意）") {
                TextEditor(text: $glossaryText)
                    .frame(minHeight: 80)
                Text("「原語=訳語」の形式で、1行に1件ずつ入力します。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("設定")
        }
    }

    private var actionSection: some View {
        Section {
            Button {
                Task { await runTranslation() }
            } label: {
                HStack {
                    Spacer()
                    if isLoading {
                        ProgressView()
                        Text("翻訳中…")
                    } else {
                        Text("翻訳する")
                            .fontWeight(.semibold)
                    }
                    Spacer()
                }
            }
            .disabled(isLoading || trimmedInput.isEmpty || inputText.count > maxCharacters)

            if isLoading {
                Text("サーバーが起動中の場合は、開始まで時間がかかることがあります。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - エラー

    private func errorSection(message: String) -> some View {
        Section {
            Label(message, systemImage: "exclamationmark.triangle")
                .foregroundStyle(.red)
            if errorIsBusy {
                Text("別の翻訳の処理が終わってから、もう一度お試しください。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("エラー")
        }
    }

    // MARK: - 結果

    private func resultSection(result: TranslateResponse) -> some View {
        Group {
            Section {
                Text(result.translation)
                    .textSelection(.enabled)
                    .font(.body)
                Button {
                    UIPasteboard.general.string = result.translation
                    copied = true
                } label: {
                    Label(copied ? "コピーしました" : "訳文をコピー", systemImage: copied ? "checkmark" : "doc.on.doc")
                }
            } header: {
                Text("訳文")
            } footer: {
                Text(metaSummary(for: result))
            }

            if !result.documentChecks.isEmpty {
                Section {
                    ForEach(result.documentChecks) { check in
                        Label(check.message, systemImage: "info.circle")
                            .font(.callout)
                    }
                } header: {
                    Text("チェック")
                }
            }

            if !result.combinedBacktranslation.isEmpty {
                Section {
                    Text(result.combinedBacktranslation)
                        .textSelection(.enabled)
                } header: {
                    Text("逆翻訳（訳文を元の言語に戻したもの）")
                }
            }

            if result.sentences.count > 1 {
                Section {
                    DisclosureGroup("文ごとの詳細（\(result.sentences.count)文）") {
                        ForEach(Array(result.sentences.enumerated()), id: \.offset) { _, sentence in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(sentence.source)
                                    .font(.callout)
                                    .foregroundStyle(.secondary)
                                Text(sentence.translation)
                                    .font(.callout)
                                if let back = sentence.backtranslation, !back.isEmpty {
                                    Text("逆翻訳：\(back)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
        }
    }

    // MARK: - 処理

    private var trimmedInput: String {
        inputText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func metaSummary(for result: TranslateResponse) -> String {
        var source = result.sourceLanguage.label
        if result.sourceLanguage.auto {
            source += "（自動判定）"
        }
        let style = TranslationOptions.label(for: result.style, in: TranslationOptions.styles)
        return "入力言語：\(source)／出力：\(result.targetLanguage.label)／文体：\(style)／状態：\(statusLabel(result.status))"
    }

    private func statusLabel(_ status: String) -> String {
        switch status {
        case "READY": return "完了"
        case "REVIEW": return "要確認"
        case "HOLD": return "保留"
        default: return status
        }
    }

    private func runTranslation() async {
        isLoading = true
        errorMessage = nil
        errorIsBusy = false
        copied = false
        defer { isLoading = false }

        let request = TranslateRequest(
            text: trimmedInput,
            source: sourceCode,
            target: targetCode,
            style: styleCode,
            glossary: glossaryText.trimmingCharacters(in: .whitespacesAndNewlines),
            backtranslation: backtranslationEnabled
        )

        do {
            let response = try await service.translate(request)
            result = response
            historyStore.add(
                HistoryEntry(
                    response: response,
                    sourceText: trimmedInput,
                    styleLabel: TranslationOptions.label(for: styleCode, in: TranslationOptions.styles)
                )
            )
        } catch let error as TranslationServiceError {
            errorMessage = error.errorDescription
            errorIsBusy = error.isBusy
        } catch {
            errorMessage = "通信に失敗しました。時間をおいて再試行してください。"
        }
    }
}

#Preview {
    TranslateView()
        .environmentObject(HistoryStore())
}
