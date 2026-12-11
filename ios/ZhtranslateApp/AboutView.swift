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
                    Text("日本語などの文章を、中国語（簡体字・繁体字）に翻訳するアプリです。出力形式や文体を選んだり、用語集で訳語を指定したりできます。")
                } header: {
                    Text("このアプリについて")
                }

                Section {
                    Text("翻訳は、インターネット経由で翻訳サーバーに接続して行います。入力した文章は、翻訳処理のためにサーバーへ送信されます。サーバーの起動直後は、翻訳に時間がかかることがあります。")
                } header: {
                    Text("翻訳の仕組み")
                }

                Section {
                    Text("翻訳履歴は、この端末の中にのみ保存されます。履歴が外部へ送信されることはありません。履歴は「履歴」タブからいつでも削除できます。")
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
