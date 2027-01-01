import PhotosUI
import SwiftUI
import UIKit

struct TranslateView: View {
    @EnvironmentObject private var historyStore: HistoryStore
    @EnvironmentObject private var appState: AppState

    @State private var inputText = ""
    @AppStorage("sourceCode") private var sourceCode = "auto"
    @AppStorage("targetCode") private var targetCode = "cn"
    @AppStorage("styleCode") private var styleCode = "formal"
    @AppStorage("glossaryText") private var glossaryText = ""
    @AppStorage("backtranslationEnabled") private var backtranslationEnabled = true
    @AppStorage("showPinyin") private var showPinyin = true
    @AppStorage("offlineMode") private var offlineMode = false
    @State private var settingsExpanded = false

    @FocusState private var inputFocused: Bool
    @FocusState private var glossaryFocused: Bool

    @State private var isLoading = false
    @State private var result: TranslateResponse?
    @State private var errorMessage: String?
    @State private var errorIsBusy = false
    @State private var errorIsNetwork = false
    @State private var copied = false

    // 待ち時間対策（ウォームアップ・自動リトライ・経過表示・キャンセル）
    @State private var translationTask: Task<Void, Never>?
    @State private var elapsedSeconds = 0
    @State private var busyRetryCount = 0
    @State private var didWarmUp = false

    // 音声入力・画像取り込み
    @StateObject private var voiceInput = VoiceInputController()
    @StateObject private var speechPlayer = SpeechPlayer()
    @State private var voiceBaseText = ""
    @State private var photoPickerPresented = false
    @State private var photoItem: PhotosPickerItem?
    @State private var showingCamera = false
    @State private var isProcessingImage = false

    private let service = TranslationService()
    private let maxCharacters = 20_000

    var body: some View {
        NavigationStack {
            Form {
                inputSection
                settingsSection
                actionArea
                if let errorMessage {
                    errorSection(message: errorMessage)
                }
                if let result {
                    resultSection(result: result)
                }
            }
            .navigationTitle("中国語翻訳")
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("閉じる") {
                        inputFocused = false
                        glossaryFocused = false
                    }
                }
            }
            .photosPicker(isPresented: $photoPickerPresented, selection: $photoItem, matching: .images)
            .fullScreenCover(isPresented: $showingCamera) {
                CameraPicker { image in
                    Task { await processImage(image) }
                }
                .ignoresSafeArea()
            }
            .onChange(of: photoItem) { _, newItem in
                guard let newItem else { return }
                Task {
                    if let data = try? await newItem.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        await processImage(image)
                    } else {
                        errorMessage = "画像を読み込めませんでした。"
                    }
                    photoItem = nil
                }
            }
            .onChange(of: appState.draftText) { _, newValue in
                consumeDraft(newValue)
            }
            .onAppear {
                consumeDraft(appState.draftText)
            }
            .task {
                await warmUpIfNeeded()
            }
            .task(id: isLoading) {
                elapsedSeconds = 0
                busyRetryCount = 0
                guard isLoading else { return }
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(1))
                    if Task.isCancelled { return }
                    elapsedSeconds += 1
                }
            }
        }
    }

    // MARK: - 入力

    private var inputSection: some View {
        Section {
            TextEditor(text: $inputText)
                .frame(minHeight: 140)
                .focused($inputFocused)
            HStack(spacing: 20) {
                Button {
                    toggleVoiceInput()
                } label: {
                    Image(systemName: voiceInput.isRecording ? "stop.circle.fill" : "mic")
                        .font(.title3)
                        .foregroundStyle(voiceInput.isRecording ? .red : .accentColor)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(voiceInput.isRecording ? "停止" : "音声入力")

                Menu {
                    Button {
                        photoPickerPresented = true
                    } label: {
                        Label("写真から選ぶ", systemImage: "photo")
                    }
                    Button {
                        showingCamera = true
                    } label: {
                        Label("カメラで撮る", systemImage: "camera")
                    }
                } label: {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.title3)
                }
                .accessibilityLabel("画像から")

                Spacer()

                if !inputText.isEmpty {
                    Button("消去") {
                        inputText = ""
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                }
                Text("\(inputText.count) / \(maxCharacters)字")
                    .font(.caption)
                    .foregroundStyle(inputText.count > maxCharacters ? .red : .secondary)
            }
            if voiceInput.isRecording {
                Label("聞き取り中… 話してください", systemImage: "waveform")
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            if let voiceError = voiceInput.errorMessage {
                Text(voiceError)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            if isProcessingImage {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("画像から文字を読み取っています…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("原文")
        }
    }

    private var settingsSection: some View {
        Section {
            DisclosureGroup(isExpanded: $settingsExpanded) {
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
                Toggle("ピンインを表示する", isOn: $showPinyin)
                if #available(iOS 18.0, *) {
                    Toggle("オフライン翻訳を使う", isOn: $offlineMode)
                }
                DisclosureGroup("用語集（任意）") {
                    TextEditor(text: $glossaryText)
                        .frame(minHeight: 80)
                        .focused($glossaryFocused)
                    Text("「原語=訳語」の形式で、1行に1件ずつ入力します。入力内容は次回も残ります。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } label: {
                Text("設定")
            }
        }
    }

    // MARK: - 実行

    @ViewBuilder
    private var actionArea: some View {
        if offlineMode {
            if #available(iOS 18.0, *) {
                OfflineTranslateSection(
                    inputText: trimmedInput,
                    sourceCode: sourceCode,
                    targetCode: targetCode,
                    backtranslationEnabled: backtranslationEnabled,
                    onCompleted: { translation, backtranslation in
                        handleOfflineResult(translation: translation, backtranslation: backtranslation)
                    },
                    onFailed: { message in
                        errorMessage = message
                    }
                )
            } else {
                actionSection
            }
        } else {
            actionSection
        }
    }

    private var actionSection: some View {
        Section {
            Button {
                startTranslation()
            } label: {
                HStack {
                    Spacer()
                    if isLoading {
                        ProgressView()
                        Text("翻訳中…（\(elapsedSeconds)秒）")
                    } else {
                        Text("翻訳する")
                            .fontWeight(.semibold)
                    }
                    Spacer()
                }
            }
            .disabled(isLoading || trimmedInput.isEmpty || inputText.count > maxCharacters)

            if isLoading {
                Button("キャンセル", role: .destructive) {
                    translationTask?.cancel()
                }
                if busyRetryCount > 0 {
                    Text("サーバーが他の翻訳を処理中です。自動で再試行しています…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else if elapsedSeconds >= 15 {
                    Text("サーバーの起動直後は、翻訳に1分ほどかかることがあります。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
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
            if errorIsNetwork && !offlineMode {
                if #available(iOS 18.0, *) {
                    Button("オフライン翻訳に切り替える") {
                        offlineMode = true
                        errorMessage = nil
                    }
                }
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
                if showPinyin {
                    Text(PinyinHelper.pinyin(for: result.translation))
                        .textSelection(.enabled)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                HStack(spacing: 28) {
                    Button {
                        UIPasteboard.general.string = result.translation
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
                                result.translation,
                                language: SpeechPlayer.voiceLanguage(forTargetCode: targetCode)
                            )
                        }
                    } label: {
                        Image(systemName: speechPlayer.isSpeaking ? "stop.circle" : "speaker.wave.2")
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(speechPlayer.isSpeaking ? "停止" : "読み上げ")

                    ShareLink(item: result.translation) {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("共有")
                }
                .font(.body)

                if let bilingualFileURL = BilingualHTMLExporter.fileURL(
                    pairs: result.sentences.map { sentence in
                        BilingualHTMLExporter.Pair(
                            source: sentence.source,
                            translation: sentence.translation,
                            backtranslation: sentence.backtranslation ?? "",
                            status: sentence.status
                        )
                    },
                    sourceLabel: result.sourceLanguage.label,
                    targetLabel: result.targetLanguage.label,
                    status: result.status,
                    notes: result.documentChecks.map { "\($0.code) \($0.message)" }
                ) {
                    ShareLink(item: bilingualFileURL) {
                        Label("二言語HTMLを保存", systemImage: "doc.richtext")
                    }
                }

                if let analysisFileURL = AnalysisJSONExporter.fileURL(json: result.analysisJSONString) {
                    ShareLink(item: analysisFileURL) {
                        Label("分析JSONを保存", systemImage: "curlybraces")
                    }
                }
            } header: {
                Text("訳文")
            }

            if !result.documentChecks.isEmpty {
                Section {
                    ForEach(result.documentChecks) { check in
                        Label(check.message, systemImage: check.level == "review" ? "exclamationmark.circle" : "info.circle")
                            .font(.callout)
                            .foregroundStyle(.orange)
                    }
                } header: {
                    Text("文書チェック")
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
                                if showPinyin {
                                    Text(PinyinHelper.pinyin(for: sentence.translation))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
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

    private func consumeDraft(_ draft: String?) {
        guard let draft, !draft.isEmpty else { return }
        inputText = draft
        appState.draftText = nil
    }

    private func toggleVoiceInput() {
        if voiceInput.isRecording {
            voiceInput.stop()
            return
        }
        voiceBaseText = inputText
        voiceInput.onPartialResult = { recognized in
            inputText = voiceBaseText + recognized
        }
        voiceInput.start(sourceCode: sourceCode)
    }

    private func processImage(_ image: UIImage) async {
        isProcessingImage = true
        defer { isProcessingImage = false }
        if let text = await ImageTextExtractor.recognizeText(in: image, sourceCode: sourceCode) {
            inputText = text
            if !offlineMode {
                startTranslation()
            }
        } else {
            errorMessage = "画像から文字を読み取れませんでした。"
        }
    }

    /// アプリを開いた直後にサーバーを目覚まさせ、モデルの読み込みを先に済ませる。
    /// これにより、実際に翻訳する頃には待ち時間が短くなる。
    private func warmUpIfNeeded() async {
        guard !didWarmUp else { return }
        didWarmUp = true
        guard let health = await service.fetchHealth(),
              health.ok,
              !health.modelLoaded,
              !health.busy else {
            return
        }
        let warmUpRequest = TranslateRequest(
            text: "こんにちは。",
            source: "jpn_Jpan",
            target: "cn",
            style: "formal",
            glossary: "",
            backtranslation: false
        )
        _ = try? await service.translate(warmUpRequest)
    }

    private func startTranslation() {
        translationTask?.cancel()
        translationTask = Task {
            await runTranslation()
        }
    }

    private func runTranslation() async {
        isLoading = true
        errorMessage = nil
        errorIsBusy = false
        errorIsNetwork = false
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

        while true {
            do {
                let response = try await service.translate(request)
                if Task.isCancelled { return }
                result = response
                historyStore.add(
                    HistoryEntry(
                        response: response,
                        sourceText: trimmedInput,
                        styleLabel: TranslationOptions.label(for: styleCode, in: TranslationOptions.styles)
                    )
                )
                return
            } catch is CancellationError {
                return
            } catch let error as TranslationServiceError {
                if Task.isCancelled { return }
                if error.isBusy && elapsedSeconds < 90 {
                    // サーバーは同時に1件ずつ処理するため、処理中は少し待って自動で再試行する。
                    busyRetryCount += 1
                    do {
                        try await Task.sleep(for: .seconds(5))
                    } catch {
                        return
                    }
                    continue
                }
                errorMessage = error.errorDescription
                errorIsBusy = error.isBusy
                if case .network = error {
                    errorIsNetwork = true
                }
                return
            } catch {
                if Task.isCancelled { return }
                if let urlError = error as? URLError, urlError.code == .cancelled {
                    return
                }
                errorMessage = "通信に失敗しました。時間をおいて再試行してください。"
                errorIsNetwork = true
                return
            }
        }
    }

    /// オフライン翻訳の結果を、通常の翻訳結果と同じ形で表示・保存する。
    private func handleOfflineResult(translation: String, backtranslation: String?) {
        errorMessage = nil
        let sourceLabel = sourceCode == "auto"
            ? "日本語"
            : TranslationOptions.label(for: sourceCode, in: TranslationOptions.sources)
        let sentence = TranslateResponse.Sentence(
            source: trimmedInput,
            translation: translation,
            backtranslation: backtranslation,
            roundtripSimilarity: nil,
            status: "offline"
        )
        let response = TranslateResponse(
            status: "offline",
            sourceLanguage: TranslateResponse.SourceLanguage(code: nil, label: sourceLabel, auto: false),
            targetLanguage: TranslateResponse.TargetLanguage(
                key: targetCode,
                code: nil,
                label: TranslationOptions.label(for: targetCode, in: TranslationOptions.targets)
            ),
            style: styleCode,
            engine: "offline",
            sentenceCount: 1,
            translation: translation,
            documentChecks: [],
            sentences: [sentence]
        )
        result = response
        historyStore.add(
            HistoryEntry(response: response, sourceText: trimmedInput, styleLabel: "オフライン")
        )
    }
}

#Preview {
    TranslateView()
        .environmentObject(HistoryStore())
        .environmentObject(AppState())
}
