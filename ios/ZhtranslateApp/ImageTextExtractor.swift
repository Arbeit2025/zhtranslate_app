import SwiftUI
import UIKit
import Vision

/// 画像から文字を読み取る。Visionによる端末内OCRのため、画像を外部へ送信しない。
enum ImageTextExtractor {
    static func recognizeText(in image: UIImage, sourceCode: String) async -> String? {
        guard let cgImage = image.cgImage else { return nil }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.recognitionLanguages = languages(forSourceCode: sourceCode)
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    try handler.perform([request])
                    let text = (request.results ?? [])
                        .compactMap { $0.topCandidates(1).first?.string }
                        .joined(separator: "\n")
                    continuation.resume(returning: text.isEmpty ? nil : text)
                } catch {
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    static func languages(forSourceCode sourceCode: String) -> [String] {
        switch sourceCode {
        case "jpn_Jpan":
            return ["ja-JP"]
        case "eng_Latn":
            return ["en-US"]
        case "kor_Hang":
            return ["ko-KR"]
        case "deu_Latn":
            return ["de-DE"]
        case "zho_Hans":
            return ["zh-Hans"]
        case "zho_Hant":
            return ["zh-Hant"]
        default:
            // 自動判定では主要な言語を候補にする。
            return ["ja-JP", "zh-Hans", "zh-Hant", "en-US"]
        }
    }
}

/// カメラ撮影用のラッパー（UIImagePickerController）。
struct CameraPicker: UIViewControllerRepresentable {
    var onImage: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker

        init(_ parent: CameraPicker) {
            self.parent = parent
        }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage {
                parent.onImage(image)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}
