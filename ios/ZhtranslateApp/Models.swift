import Foundation

// MARK: - 選択肢

struct LanguageOption: Identifiable, Hashable {
    let code: String
    let label: String

    var id: String { code }
}

enum TranslationOptions {
    static let sources: [LanguageOption] = [
        LanguageOption(code: "auto", label: "自動判定"),
        LanguageOption(code: "jpn_Jpan", label: "日本語"),
        LanguageOption(code: "eng_Latn", label: "English"),
        LanguageOption(code: "kor_Hang", label: "한국어"),
        LanguageOption(code: "deu_Latn", label: "Deutsch"),
        LanguageOption(code: "zho_Hans", label: "中文（简体字）"),
        LanguageOption(code: "zho_Hant", label: "中文（繁體字）"),
    ]

    static let targets: [LanguageOption] = [
        LanguageOption(code: "cn", label: "简体中文（中国大陆）"),
        LanguageOption(code: "tw", label: "繁體中文（台灣正體）"),
        LanguageOption(code: "hk", label: "繁體中文（香港）"),
        LanguageOption(code: "hant", label: "繁體中文（通用）"),
    ]

    static let styles: [LanguageOption] = [
        LanguageOption(code: "formal", label: "フォーマル"),
        LanguageOption(code: "wikipedia", label: "Wikipedia"),
        LanguageOption(code: "neutral", label: "ニュートラル"),
    ]

    static func label(for code: String, in options: [LanguageOption]) -> String {
        options.first { $0.code == code }?.label ?? code
    }
}

// MARK: - API リクエスト

struct TranslateRequest: Encodable {
    let text: String
    let source: String
    let target: String
    let style: String
    let glossary: String
    let backtranslation: Bool
}

// MARK: - API レスポンス

struct TranslateResponse: Decodable {
    struct SourceLanguage: Decodable {
        let code: String?
        let label: String
        let auto: Bool
    }

    struct TargetLanguage: Decodable {
        let key: String
        let code: String?
        let label: String
    }

    struct DocumentCheck: Decodable, Identifiable {
        let level: String?
        let code: String
        let message: String

        var id: String { code + message }
    }

    struct Sentence: Decodable {
        let source: String
        let translation: String
        let backtranslation: String?
        let roundtripSimilarity: Double?
        let status: String

        enum CodingKeys: String, CodingKey {
            case source
            case translation
            case backtranslation
            case roundtripSimilarity = "roundtrip_similarity"
            case status
        }
    }

    let status: String
    let sourceLanguage: SourceLanguage
    let targetLanguage: TargetLanguage
    let style: String
    let engine: String
    let sentenceCount: Int
    let translation: String
    let documentChecks: [DocumentCheck]
    let sentences: [Sentence]

    enum CodingKeys: String, CodingKey {
        case status
        case sourceLanguage = "source_language"
        case targetLanguage = "target_language"
        case style
        case engine
        case sentenceCount = "sentence_count"
        case translation
        case documentChecks = "document_checks"
        case sentences
    }

    /// 逆翻訳が返ってきた文だけを順につないだ表示用テキスト。
    var combinedBacktranslation: String {
        sentences
            .map { $0.backtranslation ?? "" }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }
}

struct APIErrorResponse: Decodable {
    let error: String
    let code: String?
}

// MARK: - 履歴

struct HistoryEntry: Codable, Identifiable {
    let id: UUID
    let date: Date
    let sourceText: String
    let sourceSummary: String
    let targetLabel: String
    let targetKey: String
    let styleLabel: String
    let status: String
    let translation: String
    let backtranslation: String
    let checkMessages: [String]
    var isFavorite: Bool

    init(response: TranslateResponse, sourceText: String, styleLabel: String) {
        self.id = UUID()
        self.date = Date()
        self.sourceText = sourceText
        if response.sourceLanguage.auto {
            self.sourceSummary = "\(response.sourceLanguage.label)（自動判定）"
        } else {
            self.sourceSummary = response.sourceLanguage.label
        }
        self.targetLabel = response.targetLanguage.label
        self.targetKey = response.targetLanguage.key
        self.styleLabel = styleLabel
        self.status = response.status
        self.translation = response.translation
        self.backtranslation = response.combinedBacktranslation
        self.checkMessages = response.documentChecks.map { $0.message }
        self.isFavorite = false
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case date
        case sourceText
        case sourceSummary
        case targetLabel
        case targetKey
        case styleLabel
        case status
        case translation
        case backtranslation
        case checkMessages
        case isFavorite
    }

    /// 以前のバージョンで保存された履歴（targetKey・isFavorite を持たない）も読み込めるようにする。
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        date = try container.decode(Date.self, forKey: .date)
        sourceText = try container.decode(String.self, forKey: .sourceText)
        sourceSummary = try container.decode(String.self, forKey: .sourceSummary)
        targetLabel = try container.decode(String.self, forKey: .targetLabel)
        targetKey = try container.decodeIfPresent(String.self, forKey: .targetKey) ?? "cn"
        styleLabel = try container.decode(String.self, forKey: .styleLabel)
        status = try container.decode(String.self, forKey: .status)
        translation = try container.decode(String.self, forKey: .translation)
        backtranslation = try container.decode(String.self, forKey: .backtranslation)
        checkMessages = try container.decode([String].self, forKey: .checkMessages)
        isFavorite = try container.decodeIfPresent(Bool.self, forKey: .isFavorite) ?? false
    }
}
