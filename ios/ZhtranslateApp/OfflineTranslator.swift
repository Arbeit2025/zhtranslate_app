import SwiftUI
import Translation

/// オフライン翻訳（iOS 18以降）の言語対応付け。
/// iOS標準の翻訳機能で端末内処理するため、テキストを外部へ送信しない。
@available(iOS 18.0, *)
enum OfflineTranslator {
    static func sourceLanguage(forSourceCode sourceCode: String) -> Locale.Language {
        switch sourceCode {
        case "eng_Latn":
            return Locale.Language(identifier: "en")
        case "kor_Hang":
            return Locale.Language(identifier: "ko")
        case "deu_Latn":
            return Locale.Language(identifier: "de")
        case "zho_Hans":
            return Locale.Language(identifier: "zh-Hans")
        case "zho_Hant":
            return Locale.Language(identifier: "zh-Hant")
        default:
            // 日本語と自動判定は日本語として扱う。
            return Locale.Language(identifier: "ja")
        }
    }

    static func targetLanguage(forTargetCode targetCode: String) -> Locale.Language {
        switch targetCode {
        case "cn":
            return Locale.Language(identifier: "zh-Hans")
        default:
            // 繁体字の地域別表記（台灣・香港・通用）はいずれも繁体字として扱う。
            return Locale.Language(identifier: "zh-Hant")
        }
    }

    /// 長い文章を文の区切りで適度な大きさに分ける。
    static func chunks(of text: String, maxLength: Int = 800) -> [String] {
        var result: [String] = []
        var current = ""
        for character in text {
            current.append(character)
            if current.count >= maxLength && "。．.！？!?\n".contains(character) {
                result.append(current)
                current = ""
            }
        }
        if !current.isEmpty {
            result.append(current)
        }
        return result.isEmpty ? [text] : result
    }
}

/// オフライン翻訳の実行セクション。
/// 翻訳タブの設定でオフラインが選ばれているとき、通常の翻訳ボタンの代わりに表示する。
@available(iOS 18.0, *)
struct OfflineTranslateSection: View {
    let inputText: String
    let sourceCode: String
    let targetCode: String
    let backtranslationEnabled: Bool
    var onCompleted: (_ translation: String, _ backtranslation: String?) -> Void
    var onFailed: (_ message: String) -> Void

    private enum Phase {
        case idle
        case forward
        case backward
    }

    @State private var configuration: TranslationSession.Configuration?
    @State private var phase: Phase = .idle
    @State private var isWorking = false
    @State private var workingText = ""
    @State private var forwardResult = ""

    var body: some View {
        Section {
            Button {
                startForward()
            } label: {
                HStack {
                    Spacer()
                    if isWorking {
                        ProgressView()
                        Text("オフライン翻訳中…")
                    } else {
                        Text("オフラインで翻訳する")
                            .fontWeight(.semibold)
                    }
                    Spacer()
                }
            }
            .disabled(isWorking || inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

            Text("端末内で翻訳します。文体・用語集・文書チェックは使えません。初回は言語データのダウンロードが必要です。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .translationTask(configuration) { session in
            await run(session)
        }
    }

    private func startForward() {
        workingText = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        forwardResult = ""
        phase = .forward
        isWorking = true
        let source = OfflineTranslator.sourceLanguage(forSourceCode: sourceCode)
        let target = OfflineTranslator.targetLanguage(forTargetCode: targetCode)
        if configuration == nil {
            configuration = TranslationSession.Configuration(source: source, target: target)
        } else {
            configuration?.source = source
            configuration?.target = target
            configuration?.invalidate()
        }
    }

    private func run(_ session: TranslationSession) async {
        guard phase != .idle else { return }
        do {
            if phase == .forward {
                let status = await LanguageAvailability().status(
                    from: OfflineTranslator.sourceLanguage(forSourceCode: sourceCode),
                    to: OfflineTranslator.targetLanguage(forTargetCode: targetCode)
                )
                if status == .unsupported {
                    await finishWithFailure("この言語の組み合わせはオフライン翻訳に対応していません。")
                    return
                }
            }
            try await session.prepareTranslation()
            let sourceText = phase == .forward ? workingText : forwardResult
            var translated = ""
            for chunk in OfflineTranslator.chunks(of: sourceText) {
                let response = try await session.translate(chunk)
                translated += response.targetText
            }
            if phase == .forward {
                if backtranslationEnabled {
                    forwardResult = translated
                    phase = .backward
                    let source = OfflineTranslator.targetLanguage(forTargetCode: targetCode)
                    let target = OfflineTranslator.sourceLanguage(forSourceCode: sourceCode)
                    configuration?.source = source
                    configuration?.target = target
                    configuration?.invalidate()
                } else {
                    await finishWithSuccess(translation: translated, backtranslation: nil)
                }
            } else {
                await finishWithSuccess(translation: forwardResult, backtranslation: translated)
            }
        } catch {
            await finishWithFailure("オフライン翻訳に失敗しました。言語データのダウンロード状況を確認して、もう一度お試しください。")
        }
    }

    @MainActor
    private func finishWithSuccess(translation: String, backtranslation: String?) {
        phase = .idle
        isWorking = false
        onCompleted(translation, backtranslation)
    }

    @MainActor
    private func finishWithFailure(_ message: String) {
        phase = .idle
        isWorking = false
        onFailed(message)
    }
}
