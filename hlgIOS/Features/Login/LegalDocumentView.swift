import SwiftUI
import WebKit

enum LegalDocument: String, Identifiable, Hashable {
    case registration
    case privacy

    var id: String { rawValue }

    var title: String {
        switch self {
        case .registration: "用户注册协议"
        case .privacy: "隐私政策"
        }
    }

    var configKey: String {
        switch self {
        case .registration: "XSW_REGISTER_PROTOC"
        case .privacy: "XSW_PRIVACY_PROTOC"
        }
    }
}

struct LegalDocumentLink<Label: View>: View {
    let document: LegalDocument
    private let label: () -> Label

    init(
        document: LegalDocument,
        @ViewBuilder label: @escaping () -> Label
    ) {
        self.document = document
        self.label = label
    }

    var body: some View {
        NavigationLink {
            LegalDocumentView(document: document)
        } label: {
            label()
        }
    }
}

struct LegalDocumentView: View {
    let document: LegalDocument

    @State private var content = ""
    @State private var isLoading = true
    @State private var errorMessage: String?

    var body: some View {
        Group {
            if isLoading {
                VStack(spacing: 12) {
                    ProgressView()
                    Text("正在加载协议内容")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.ink2)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let errorMessage {
                EmptyStateView(
                    icon: "wifi.exclamationmark",
                    title: "协议加载失败",
                    message: errorMessage,
                    actionTitle: "重试",
                    action: { Task { await loadDocument() } }
                )
            } else {
                LegalHTMLWebView(html: styledHTML(content))
            }
        }
        .background(Theme.canvas)
        .navigationTitle(document.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .task(id: document) {
            await loadDocument()
        }
    }

    private func loadDocument() async {
        isLoading = true
        errorMessage = nil
        do {
            let html = try await MallAPI.legalDocument(
                configKey: document.configKey
            )
            guard !Task.isCancelled else { return }
            let body = html.replacingOccurrences(
                of: #"^\s*<h1[^>]*>.*?</h1>\s*"#,
                with: "",
                options: [.regularExpression, .caseInsensitive]
            )
            .replacingOccurrences(
                of: "${name}",
                with: "贵州鑫旺谷网络科技有限公司"
            )
            .replacingOccurrences(
                of: "${email}",
                with: "zjwzpgc@outlook.com"
            )
            .replacingOccurrences(of: "心选工坊", with: AppBrand.name)
            guard !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw APIError.decoding("协议内容为空")
            }
            content = body
            isLoading = false
        } catch {
            if error is CancellationError {
                return
            }
            isLoading = false
            errorMessage = (error as? LocalizedError)?.errorDescription
                ?? error.localizedDescription
        }
    }

    private func styledHTML(_ body: String) -> String {
        """
        <!doctype html>
        <html lang="zh-CN">
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1">
        <meta name="color-scheme" content="light">
        <style>
        :root { color-scheme: light; }
        * { box-sizing: border-box; }
        html, body {
          margin: 0;
          padding: 0;
          background: #FBFAF7;
          color: #6E6E73;
          font-family: -apple-system, BlinkMacSystemFont, "PingFang SC", sans-serif;
          font-size: 15px;
          line-height: 1.78;
          -webkit-text-size-adjust: 100%;
          word-break: break-word;
        }
        body { padding: 20px 20px 48px; }
        h1, h2, h3 {
          color: #17171A;
          line-height: 1.4;
          margin: 1.45em 0 0.65em;
        }
        h1 { font-size: 24px; }
        h2 {
          color: #C2410C;
          font-size: 18px;
          padding-bottom: 8px;
          border-bottom: 1px solid #EDEDF0;
        }
        h3 { font-size: 16px; }
        p { margin: 0.7em 0; }
        ol, ul { margin: 0.7em 0; padding-left: 1.45em; }
        li { margin: 0.35em 0; }
        strong { color: #17171A; font-weight: 600; }
        code {
          color: #17171A;
          background: #FFFFFF;
          border: 1px solid #EDEDF0;
          border-radius: 5px;
          padding: 1px 4px;
          font-family: inherit;
        }
        a { color: #C2410C; text-decoration: none; }
        blockquote {
          margin: 1em 0;
          padding: 10px 14px;
          background: #FFFFFF;
          border-left: 3px solid #C2410C;
          border-radius: 0 8px 8px 0;
        }
        table { width: 100%; border-collapse: collapse; }
        th, td { padding: 7px; border: 1px solid #EDEDF0; text-align: left; }
        </style>
        </head>
        <body>\(body)</body>
        </html>
        """
    }
}

private struct LegalHTMLWebView: UIViewRepresentable {
    let html: String

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = false

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = UIColor(
            red: 0xFB / 255,
            green: 0xFA / 255,
            blue: 0xF7 / 255,
            alpha: 1
        )
        webView.scrollView.contentInsetAdjustmentBehavior = .automatic
        context.coordinator.loadedHTML = html
        webView.loadHTMLString(html, baseURL: nil)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        guard context.coordinator.loadedHTML != html else { return }
        context.coordinator.loadedHTML = html
        webView.loadHTMLString(html, baseURL: nil)
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var loadedHTML: String?

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            guard navigationAction.navigationType == .linkActivated,
                  let url = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }

            if ["http", "https", "mailto", "tel"].contains(
                url.scheme?.lowercased() ?? ""
            ) {
                UIApplication.shared.open(url)
            }
            decisionHandler(.cancel)
        }
    }
}
