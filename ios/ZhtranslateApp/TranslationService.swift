import Foundation

enum TranslationServiceError: LocalizedError {
    case server(message: String, code: String?)
    case unexpectedStatus(Int)
    case decodingFailed
    case network(URLError)

    var isBusy: Bool {
        if case .server(_, let code) = self {
            return code == "BUSY"
        }
        return false
    }

    var errorDescription: String? {
        switch self {
        case .server(let message, _):
            return message
        case .unexpectedStatus(let status):
            return "サーバーから予期しない応答が返りました（\(status)）。時間をおいて再試行してください。"
        case .decodingFailed:
            return "サーバーの応答を読み取れませんでした。時間をおいて再試行してください。"
        case .network(let urlError):
            if urlError.code == .timedOut {
                return "通信がタイムアウトしました。サーバー起動中の場合は、少し待ってから再試行してください。"
            }
            return "通信に失敗しました。ネットワーク接続を確認して再試行してください。"
        }
    }
}

struct ServerHealth: Decodable {
    let ok: Bool
    let modelLoaded: Bool
    let busy: Bool

    enum CodingKeys: String, CodingKey {
        case ok
        case modelLoaded = "model_loaded"
        case busy
    }
}

struct TranslationService {
    private static let endpoint = URL(string: "https://zhtranslate.onrender.com/api/translate")!
    private static let healthEndpoint = URL(string: "https://zhtranslate.onrender.com/api/health")!

    /// サーバーの状態確認。起動直後の目覚ましと、モデル読み込み済みかの判定に使う。
    func fetchHealth() async -> ServerHealth? {
        var request = URLRequest(url: Self.healthEndpoint, timeoutInterval: 60)
        request.httpMethod = "GET"
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse,
              http.statusCode == 200 else {
            return nil
        }
        return try? JSONDecoder().decode(ServerHealth.self, from: data)
    }

    func translate(_ body: TranslateRequest) async throws -> TranslateResponse {
        var request = URLRequest(url: Self.endpoint, timeoutInterval: 180)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(body)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch let error as URLError {
            throw TranslationServiceError.network(error)
        }

        guard let http = response as? HTTPURLResponse else {
            throw TranslationServiceError.unexpectedStatus(-1)
        }

        if http.statusCode == 200 {
            do {
                var decoded = try JSONDecoder().decode(TranslateResponse.self, from: data)
                // Web版の「分析JSON」と同じく、応答そのままを整形して保持する。
                if let object = try? JSONSerialization.jsonObject(with: data),
                   let pretty = try? JSONSerialization.data(
                       withJSONObject: object,
                       options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
                   ) {
                    decoded.rawAnalysisJSON = String(data: pretty, encoding: .utf8)
                }
                return decoded
            } catch {
                throw TranslationServiceError.decodingFailed
            }
        }

        if let apiError = try? JSONDecoder().decode(APIErrorResponse.self, from: data) {
            throw TranslationServiceError.server(message: apiError.error, code: apiError.code)
        }
        throw TranslationServiceError.unexpectedStatus(http.statusCode)
    }
}
