import Foundation

/// 原文と訳文を対にした、オフラインで読める単一HTMLファイルを作る。
/// 表示切替はradioとCSSのみで動くため、JavaScriptが動かないプレビューでも切り替えられる。
enum BilingualHTMLExporter {
    struct Pair {
        let source: String
        let translation: String
        let backtranslation: String
        let status: String
    }

    static func fileURL(
        pairs: [Pair],
        sourceLabel: String,
        targetLabel: String,
        status: String,
        notes: [String] = [],
        date: Date = Date()
    ) -> URL? {
        let html = html(
            pairs: pairs,
            sourceLabel: sourceLabel,
            targetLabel: targetLabel,
            status: status,
            notes: notes,
            date: date
        )
        let stampFormatter = DateFormatter()
        stampFormatter.locale = Locale(identifier: "en_US_POSIX")
        stampFormatter.dateFormat = "yyyyMMdd-HHmm"
        let fileName = "zhtranslate-bilingual-\(stampFormatter.string(from: date)).html"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        do {
            try html.write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }

    static func pairs(for entry: HistoryEntry) -> [Pair] {
        let sources = paragraphs(entry.sourceText)
        let translations = paragraphs(entry.translation)
        if sources.count > 1, sources.count == translations.count {
            return zip(sources, translations).map { source, translation in
                Pair(source: source, translation: translation, backtranslation: "", status: entry.status)
            }
        }
        return [
            Pair(
                source: entry.sourceText,
                translation: entry.translation,
                backtranslation: entry.backtranslation,
                status: entry.status
            )
        ]
    }

    static func html(
        pairs: [Pair],
        sourceLabel: String,
        targetLabel: String,
        status: String,
        notes: [String] = [],
        date: Date = Date()
    ) -> String {
        let firstText = pairs.first?.source
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let title = firstText.isEmpty
            ? "二言語表示"
            : String(firstText.prefix(60)) + (firstText.count > 60 ? "…" : "")

        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "ja_JP")
        dateFormatter.dateStyle = .medium
        dateFormatter.timeStyle = .short

        let pairHTML = pairs.enumerated().map { index, pair in
            let backtranslation = pair.backtranslation.isEmpty
                ? ""
                : "<p class=\"back\"><span>逆翻訳</span>\(escape(pair.backtranslation))</p>"
            return """
            <article class="pair">
              <div class="pair-head"><span>\(index + 1)</span><span class="status">\(escape(pair.status))</span></div>
              <p class="source">\(escape(pair.source))</p>
              <p class="translation">\(escape(pair.translation.isEmpty ? "［翻訳保留］" : pair.translation))</p>
              \(backtranslation)
            </article>
            """
        }.joined(separator: "\n")

        let notesHTML = notes.isEmpty
            ? ""
            : """
            <section class="notes"><h2>文書チェック</h2><ul>
            \(notes.map { "<li>\(escape($0))</li>" }.joined(separator: "\n"))
            </ul></section>
            """

        return """
        <!doctype html>
        <html lang="ja">
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width,initial-scale=1">
        <title>\(escape(title)) | 二言語表示</title>
        <style>
        :root{color-scheme:light dark;--bg:#f6f7f9;--card:#fff;--ink:#172033;--muted:#667085;--line:#dfe3ea;--accent:#315efb;--soft:#eef3ff}
        *{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--ink);font:17px/1.75 system-ui,-apple-system,BlinkMacSystemFont,"Segoe UI",sans-serif}
        main{width:min(860px,calc(100% - 28px));margin:0 auto;padding:34px 0 64px}
        header{margin-bottom:22px}h1{font-size:clamp(24px,5vw,38px);line-height:1.35;margin:0 0 10px;overflow-wrap:anywhere}
        .meta{color:var(--muted);font-size:14px}.controls{position:sticky;top:0;z-index:2;display:flex;gap:8px;flex-wrap:wrap;padding:12px 0;background:var(--bg)}
        .mode-radio{position:absolute;opacity:0;pointer-events:none}
        .controls label{border:1px solid var(--line);background:var(--card);color:var(--ink);border-radius:999px;padding:8px 14px;font-size:14px;font-weight:700;cursor:pointer}
        #mode-bilingual:checked~main label[for="mode-bilingual"],#mode-translation:checked~main label[for="mode-translation"],#mode-source:checked~main label[for="mode-source"]{background:var(--accent);border-color:var(--accent);color:#fff}
        .pair,.notes{background:var(--card);border:1px solid var(--line);border-radius:16px;padding:18px 20px;margin:14px 0}
        .pair-head{display:flex;justify-content:space-between;color:var(--muted);font-size:13px;font-weight:700}
        .status{color:var(--accent)}p{margin:8px 0;overflow-wrap:anywhere;white-space:pre-wrap}
        .source{color:var(--muted)}.translation{font-size:1.08em;font-weight:650}
        .back{color:var(--muted);font-size:.92em}.back span{display:inline-block;background:var(--soft);border-radius:999px;padding:1px 8px;margin-right:8px;font-size:.82em;font-weight:700}
        footer{color:var(--muted);font-size:13px;margin-top:28px}
        #mode-translation:checked~main .source,#mode-translation:checked~main .back{display:none}
        #mode-source:checked~main .translation,#mode-source:checked~main .back{display:none}
        @media(prefers-color-scheme:dark){:root{--bg:#10131a;--card:#191e29;--ink:#edf1f8;--muted:#a7b0c0;--line:#30394b;--soft:#22315f}}
        @media print{.controls{display:none}body{background:#fff}main{width:100%;padding:0}.pair,.notes{break-inside:avoid}}
        </style>
        </head>
        <body>
        <input class="mode-radio" type="radio" name="mode" id="mode-bilingual" checked>
        <input class="mode-radio" type="radio" name="mode" id="mode-translation">
        <input class="mode-radio" type="radio" name="mode" id="mode-source">
        <main>
        <header>
        <h1>\(escape(title))</h1>
        <div class="meta">\(escape(sourceLabel)) → \(escape(targetLabel)) ・ \(escape(status)) ・ 保存日時 \(escape(dateFormatter.string(from: date)))</div>
        </header>
        <nav class="controls" aria-label="表示切替">
        <label for="mode-bilingual">二言語</label>
        <label for="mode-translation">訳文のみ</label>
        <label for="mode-source">原文のみ</label>
        </nav>
        \(pairHTML)
        \(notesHTML)
        <footer>zhtranslateで保存した二言語表示です。このファイルは外部通信なしでオフライン表示できます。</footer>
        </main>
        </body>
        </html>
        """
    }

    private static func paragraphs(_ text: String) -> [String] {
        text.components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private static func escape(_ text: String) -> String {
        text
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&#39;")
    }
}

/// Web版の「分析JSON」と同じ内容のJSONファイルを共有用に書き出す。
enum AnalysisJSONExporter {
    static func fileURL(json: String) -> URL? {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("chinese-accuracy-analysis.json")
        do {
            try json.write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }

    /// 履歴詳細用。保存済みの分析JSONがあればそれを、旧履歴では
    /// 保存されている項目から同じキー名で組み立てる。
    static func json(for entry: HistoryEntry) -> String {
        if let stored = entry.analysisJSON, !stored.isEmpty {
            return stored
        }
        let object: [String: Any] = [
            "status": entry.status,
            "source_language": ["label": entry.sourceSummary],
            "target_language": ["key": entry.targetKey, "label": entry.targetLabel],
            "style": entry.styleLabel,
            "translation": entry.translation,
            "document_checks": entry.checkMessages.map { ["message": $0] },
            "sentences": [[
                "source": entry.sourceText,
                "translation": entry.translation,
                "backtranslation": entry.backtranslation,
                "status": entry.status,
            ]],
        ]
        guard let data = try? JSONSerialization.data(
                  withJSONObject: object,
                  options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
              ),
              let text = String(data: data, encoding: .utf8) else { return "{}" }
        return text
    }
}
