import SwiftUI

/// タブ間の連携に使う共有状態。
/// 履歴の詳細から「この原文で翻訳する」を押したとき、原文を翻訳タブへ受け渡す。
@MainActor
final class AppState: ObservableObject {
    @Published var selectedTab: Int = 0
    /// 翻訳タブへ渡す下書きテキスト。翻訳タブが読み取ったら nil に戻す。
    @Published var draftText: String?

    func sendToTranslate(_ text: String) {
        draftText = text
        selectedTab = 0
    }
}
