import AVFoundation

/// 訳文の読み上げ。端末内蔵の音声合成を使うため、テキストを外部へ送信しない。
@MainActor
final class SpeechPlayer: NSObject, ObservableObject {
    @Published private(set) var isSpeaking = false

    private let synthesizer = AVSpeechSynthesizer()

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    /// 出力形式（簡体字・繁体字の種別）に対応する読み上げ言語。
    static func voiceLanguage(forTargetCode targetCode: String) -> String {
        switch targetCode {
        case "tw", "hk", "hant":
            return "zh-TW"
        default:
            return "zh-CN"
        }
    }

    /// 履歴に保存された出力形式ラベルから読み上げ言語を推定する。
    static func voiceLanguage(forTargetLabel targetLabel: String) -> String {
        if targetLabel.contains("台灣") || targetLabel.contains("香港") || targetLabel.contains("通用") {
            return "zh-TW"
        }
        return "zh-CN"
    }

    func speak(_ text: String, language: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        // マナーモード（消音スイッチ）でも読み上げが聞こえるよう、
        // 再生カテゴリでオーディオセッションを有効化する。
        // これをしないと、消音スイッチがオンの端末では合成しても音が出ない。
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [])
        try? session.setActive(true, options: [])

        let utterance = AVSpeechUtterance(string: trimmed)
        utterance.voice = AVSpeechSynthesisVoice(language: language)
            ?? AVSpeechSynthesisVoice.speechVoices().first { $0.language.hasPrefix("zh") }

        if synthesizer.isSpeaking {
            // 停止直後に話し始めると発話が飲み込まれることがあるため、少し空けてから開始する。
            synthesizer.stopSpeaking(at: .immediate)
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(120))
                self.synthesizer.speak(utterance)
            }
        } else {
            synthesizer.speak(utterance)
        }
    }

    func stop() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
    }
}

extension SpeechPlayer: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        Task { @MainActor in self.isSpeaking = true }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.isSpeaking = false }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in self.isSpeaking = false }
    }
}
