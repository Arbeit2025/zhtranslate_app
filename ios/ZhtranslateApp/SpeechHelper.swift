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
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: language)
        synthesizer.speak(utterance)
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
