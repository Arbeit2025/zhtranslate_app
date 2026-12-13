import SwiftUI

struct AboutView: View {
    private var versionText: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "-"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "-"
        return "\(version)（\(build)）"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("日本語などの文章を、中国語（簡体字・繁体字）に翻訳するアプリです。出力形式や文体を選んだり、用語集で訳語を指定したりできます。訳文にはピンイン（読み仮名）を表示でき、読み上げもできます。入力はキーボードのほか、音声入力と画像からの文字読み取りに対応しています。")
                } header: {
                    Text("このアプリについて")
                }

                Section {
                    Text("通常の翻訳は、インターネット経由で翻訳サーバーに接続して行います。入力した文章は、翻訳処理のためにサーバーへ送信されます。サーバーの起動直後は、翻訳に時間がかかることがあります。アプリを開くとサーバーの準備を先に始めるため、続けて翻訳すると待ち時間が短くなります。")
                    Text("オフライン翻訳（iOS 18以降で、設定から切り替え）では、iOS標準の翻訳機能で端末内処理します。この場合は文章が外部へ送信されません。音声入力の認識と画像からの文字読み取りも、端末内で処理します。")
                } header: {
                    Text("翻訳の仕組み")
                }

                Section {
                    Text("翻訳履歴は、この端末の中にのみ保存されます。履歴が外部へ送信されることはありません。履歴は「履歴」タブからいつでも削除できます。用語集の入力内容も、この端末の中にのみ保存されます。")
                } header: {
                    Text("履歴とプライバシー")
                }

                Section {
                    LabeledContent("バージョン", value: versionText)
                    LabeledContent("対応機種", value: "iPhone（iOS 17以降）")
                }
            }
            .navigationTitle("情報")
        }
    }
}

#Preview {
    AboutView()
}
