import AVFoundation
import Speech

/// 音声入力。入力言語に合わせた音声認識で、認識結果を逐次コールバックへ返す。
/// 端末上での認識に対応している場合は端末内で処理する。
@MainActor
final class VoiceInputController: ObservableObject {
    @Published private(set) var isRecording = false
    @Published var errorMessage: String?

    var onPartialResult: ((String) -> Void)?

    private let audioEngine = AVAudioEngine()
    private var recognizer: SFSpeechRecognizer?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?

    static func locale(forSourceCode sourceCode: String) -> Locale {
        switch sourceCode {
        case "eng_Latn":
            return Locale(identifier: "en-US")
        case "kor_Hang":
            return Locale(identifier: "ko-KR")
        case "deu_Latn":
            return Locale(identifier: "de-DE")
        case "zho_Hans":
            return Locale(identifier: "zh-CN")
        case "zho_Hant":
            return Locale(identifier: "zh-TW")
        default:
            // 日本語と自動判定は日本語として扱う。
            return Locale(identifier: "ja-JP")
        }
    }

    func toggle(sourceCode: String) {
        if isRecording {
            stop()
        } else {
            start(sourceCode: sourceCode)
        }
    }

    func start(sourceCode: String) {
        errorMessage = nil
        let locale = Self.locale(forSourceCode: sourceCode)
        SFSpeechRecognizer.requestAuthorization { [weak self] status in
            guard let self else { return }
            Task { @MainActor in
                guard status == .authorized else {
                    self.errorMessage = "音声認識が許可されていません。設定アプリで許可してください。"
                    return
                }
                AVAudioSession.sharedInstance().requestRecordPermission { granted in
                    Task { @MainActor in
                        if granted {
                            self.begin(locale: locale)
                        } else {
                            self.errorMessage = "マイクが許可されていません。設定アプリで許可してください。"
                        }
                    }
                }
            }
        }
    }

    private func begin(locale: Locale) {
        guard let recognizer = SFSpeechRecognizer(locale: locale), recognizer.isAvailable else {
            errorMessage = "この言語の音声認識は現在利用できません。"
            return
        }
        self.recognizer = recognizer

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            errorMessage = "マイクを開始できませんでした。"
            return
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        if recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }
        recognitionRequest = request

        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }
        audioEngine.prepare()
        do {
            try audioEngine.start()
        } catch {
            inputNode.removeTap(onBus: 0)
            errorMessage = "マイクを開始できませんでした。"
            return
        }
        isRecording = true

        recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            guard let self else { return }
            Task { @MainActor in
                if let result {
                    self.onPartialResult?(result.bestTranscription.formattedString)
                    if result.isFinal {
                        self.stop()
                    }
                } else if error != nil {
                    self.stop()
                }
            }
        }
    }

    func stop() {
        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        recognitionTask?.cancel()
        recognitionTask = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        isRecording = false
    }
}
