import Foundation

/// 中国語テキストのピンイン（声調記号つき）を端末内で生成する読み補助。
/// 文字列変換APIで処理するため、テキストを外部へ送信しない。
/// 多音字は文脈によらず代表的な読みになる場合がある。
enum PinyinHelper {
    static func pinyin(for text: String) -> String {
        let mutable = NSMutableString(string: text)
        CFStringTransform(mutable, nil, kCFStringTransformMandarinLatin, false)
        return (mutable as String).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
