import SwiftUI

struct CustomerServiceWebView: View {
    let url: URL

    @Environment(\.dismiss) private var dismiss
    @State private var pageTitle = ""

    var body: some View {
        AppWebView(
            url: url,
            loadingTitle: "正在连接客服",
            onTitleChange: { pageTitle = $0 }
        )
        .background(Theme.canvas)
        .navigationTitle(pageTitle)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    dismiss()
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 15, weight: .semibold))
                        Text("返回")
                            .font(.system(size: 15))
                    }
                    .foregroundStyle(Theme.ink)
                }
                .accessibilityLabel("返回")
            }
        }
    }
}
