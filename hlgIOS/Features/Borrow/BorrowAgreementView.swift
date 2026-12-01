import SwiftUI
import WebKit

struct BorrowAgreementView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var borrow: BorrowStore

    @State private var entryURL: URL?
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var thirdPartyURL: URL?
    @State private var showsThirdPartyPage = false
    @State private var bridgeAlertMessage: String?
    @State private var pageTitle = ""

    private var interfaceCopy: BorrowInterfaceCopy {
        self.borrow.moduleCopy?.interfaceCopy ?? .empty
    }

    var body: some View {
        Group {
            if isLoading {
                ThirdPartyPageLoadingView(
                    title: interfaceCopy.entryLoadingTitle,
                    message: interfaceCopy.entryLoadingMessage
                )
            } else if let errorMessage {
                EmptyStateView(
                    icon: "wifi.exclamationmark",
                    title: interfaceCopy.entryUnavailableTitle,
                    message: errorMessage,
                    actionTitle: "重新加载",
                    action: { Task { await loadEntryURL() } }
                )
            } else if let entryURL {
                AppWebView(
                    url: entryURL,
                    loadingTitle: interfaceCopy.webLoadingTitle,
                    handlesUniMessages: true,
                    onThirdPartyURL: openThirdPartyPage,
                    onTitleChange: { pageTitle = $0 },
                    onBridgeError: {
                        bridgeAlertMessage = interfaceCopy.invalidLinkMessage
                    }
                )
            }
        }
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
        .task(id: session.profile?.borrowFlag) {
            await loadEntryURL()
        }
        .navigationDestination(isPresented: $showsThirdPartyPage) {
            if let thirdPartyURL {
                BorrowThirdPartyPage(url: thirdPartyURL)
            }
        }
        .alert("提示", isPresented: bridgeAlertBinding) {
            Button("知道了", role: .cancel) {}
        } message: {
            Text(bridgeAlertMessage ?? "")
        }
    }

    private var bridgeAlertBinding: Binding<Bool> {
        Binding(
            get: { bridgeAlertMessage != nil },
            set: { isPresented in
                if !isPresented {
                    bridgeAlertMessage = nil
                }
            }
        )
    }

    private func loadEntryURL() async {
        guard session.isBorrowEnabled else {
            dismiss()
            return
        }

        isLoading = true
        errorMessage = nil
        do {
            let url = try await BorrowAPI.agreementEntryURL(for: session.profile)
            guard !Task.isCancelled else { return }
            entryURL = url
            isLoading = false
        } catch is CancellationError {
            return
        } catch {
            entryURL = nil
            isLoading = false
            errorMessage = message(for: error)
        }
    }

    private func message(for error: Error) -> String {
        switch error {
        case BorrowAPIError.entryUnavailable:
            return interfaceCopy.configurationUnavailableMessage
        case BorrowAPIError.configurationInvalid:
            return interfaceCopy.configurationInvalidMessage
        default:
            return (error as? LocalizedError)?.errorDescription
                ?? error.localizedDescription
        }
    }

    private func openThirdPartyPage(_ url: URL) {
        guard !showsThirdPartyPage else { return }
        thirdPartyURL = url
        showsThirdPartyPage = true
    }
}

private struct BorrowThirdPartyPage: View {
    let url: URL

    @Environment(\.dismiss) private var dismiss
    @State private var pageTitle = ""

    var body: some View {
        AppWebView(
            url: url,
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

struct AppWebView: View {
    let url: URL
    var loadingTitle = "正在打开第三方服务"
    var handlesUniMessages = false
    var onThirdPartyURL: ((URL) -> Void)?
    var onTitleChange: ((String) -> Void)?
    var onBridgeError: (() -> Void)?

    @State private var loadState: AppWebLoadState = .loading
    @State private var reloadID = UUID()

    var body: some View {
        ZStack {
            AppWebViewRepresentable(
                url: url,
                handlesUniMessages: handlesUniMessages,
                onThirdPartyURL: onThirdPartyURL,
                onTitleChange: onTitleChange,
                onBridgeError: onBridgeError,
                reloadID: reloadID,
                onLoadingStateChange: { isLoading in
                    if isLoading {
                        loadState = .loading
                    } else if loadState != .failed {
                        loadState = .loaded
                    }
                },
                onLoadFailure: {
                    loadState = .failed
                }
            )

            switch loadState {
            case .loading:
                ThirdPartyPageLoadingView(title: loadingTitle)
                    .transition(.opacity)
                    .zIndex(1)
            case .failed:
                ThirdPartyPageLoadErrorView {
                    loadState = .loading
                    reloadID = UUID()
                }
                .transition(.opacity)
                .zIndex(2)
            case .loaded:
                EmptyView()
            }
        }
        .animation(.easeInOut(duration: 0.25), value: loadState)
        .onChange(of: url) {
            loadState = .loading
            reloadID = UUID()
        }
    }
}

private enum AppWebLoadState: Equatable {
    case loading
    case loaded
    case failed
}

private struct AppWebViewRepresentable: UIViewRepresentable {
    let url: URL
    var handlesUniMessages = false
    var onThirdPartyURL: ((URL) -> Void)?
    var onTitleChange: ((String) -> Void)?
    var onBridgeError: (() -> Void)?
    let reloadID: UUID
    let onLoadingStateChange: (Bool) -> Void
    let onLoadFailure: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(
            handlesUniMessages: handlesUniMessages,
            onThirdPartyURL: onThirdPartyURL,
            onTitleChange: onTitleChange,
            onBridgeError: onBridgeError,
            onLoadingStateChange: onLoadingStateChange,
            onLoadFailure: onLoadFailure
        )
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = true
        configuration.allowsInlineMediaPlayback = true

        if handlesUniMessages {
            let controller = configuration.userContentController
            controller.add(
                context.coordinator,
                name: UniWebViewBridge.messageHandlerName
            )
            controller.addUserScript(
                WKUserScript(
                    source: UniWebViewBridge.compatibilityScript,
                    injectionTime: .atDocumentStart,
                    forMainFrameOnly: true
                )
            )
        }

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = UIColor(Theme.canvas)
        webView.scrollView.contentInsetAdjustmentBehavior = .automatic
        context.coordinator.loadedURL = url
        context.coordinator.loadedReloadID = reloadID
        context.coordinator.observeTitle(of: webView)
        context.coordinator.publishLoading(true)
        webView.load(URLRequest(url: url))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        guard context.coordinator.loadedURL != url ||
                context.coordinator.loadedReloadID != reloadID else {
            return
        }
        context.coordinator.loadedURL = url
        context.coordinator.loadedReloadID = reloadID
        context.coordinator.publishLoading(true)
        webView.load(URLRequest(url: url))
    }

    static func dismantleUIView(_ webView: WKWebView, coordinator: Coordinator) {
        webView.stopLoading()
        webView.navigationDelegate = nil
        webView.uiDelegate = nil
        webView.configuration.userContentController.removeScriptMessageHandler(
            forName: UniWebViewBridge.messageHandlerName
        )
        coordinator.stopObservingTitle()
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        let handlesUniMessages: Bool
        let onThirdPartyURL: ((URL) -> Void)?
        let onTitleChange: ((String) -> Void)?
        let onBridgeError: (() -> Void)?
        let onLoadingStateChange: (Bool) -> Void
        let onLoadFailure: () -> Void
        var loadedURL: URL?
        var loadedReloadID: UUID?
        private var titleObservation: NSKeyValueObservation?

        init(
            handlesUniMessages: Bool,
            onThirdPartyURL: ((URL) -> Void)?,
            onTitleChange: ((String) -> Void)?,
            onBridgeError: (() -> Void)?,
            onLoadingStateChange: @escaping (Bool) -> Void,
            onLoadFailure: @escaping () -> Void
        ) {
            self.handlesUniMessages = handlesUniMessages
            self.onThirdPartyURL = onThirdPartyURL
            self.onTitleChange = onTitleChange
            self.onBridgeError = onBridgeError
            self.onLoadingStateChange = onLoadingStateChange
            self.onLoadFailure = onLoadFailure
        }

        func publishLoading(_ isLoading: Bool) {
            DispatchQueue.main.async { [onLoadingStateChange] in
                onLoadingStateChange(isLoading)
            }
        }

        private func publishFailure() {
            DispatchQueue.main.async { [onLoadFailure] in
                onLoadFailure()
            }
        }

        func observeTitle(of webView: WKWebView) {
            titleObservation = webView.observe(\.title, options: [.initial, .new]) {
                [weak self] webView, _ in
                self?.publishTitle(webView.title)
            }
        }

        func stopObservingTitle() {
            titleObservation?.invalidate()
            titleObservation = nil
        }

        private func publishTitle(_ title: String?) {
            let value = (title ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            DispatchQueue.main.async { [onTitleChange] in
                onTitleChange?(value)
            }
        }

        func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage
        ) {
            guard handlesUniMessages,
                  message.name == UniWebViewBridge.messageHandlerName,
                  let payload = UniWebViewBridge.payload(from: message.body),
                  payload["action"] as? String == "three" else {
                return
            }

            let target = String(describing: payload["path"] ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard let url = WebURLPolicy.safeURL(from: target) else {
                DispatchQueue.main.async { [onBridgeError] in
                    onBridgeError?()
                }
                return
            }

            DispatchQueue.main.async { [onThirdPartyURL] in
                onThirdPartyURL?(url)
            }
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            guard let url = navigationAction.request.url,
                  let scheme = url.scheme?.lowercased() else {
                decisionHandler(.allow)
                return
            }

            if ["http", "https", "about", "data", "blob"].contains(scheme) {
                decisionHandler(.allow)
                return
            }

            if ["tel", "mailto", "sms"].contains(scheme) {
                UIApplication.shared.open(url)
            }
            decisionHandler(.cancel)
        }

        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            if navigationAction.targetFrame == nil,
               let url = navigationAction.request.url {
                webView.load(URLRequest(url: url))
            }
            return nil
        }

        func webView(
            _ webView: WKWebView,
            didStartProvisionalNavigation navigation: WKNavigation!
        ) {
            publishLoading(true)
        }

        func webView(
            _ webView: WKWebView,
            didFinish navigation: WKNavigation!
        ) {
            publishLoading(false)
        }

        func webView(
            _ webView: WKWebView,
            didFail navigation: WKNavigation!,
            withError error: Error
        ) {
            handleLoadError(error)
        }

        func webView(
            _ webView: WKWebView,
            didFailProvisionalNavigation navigation: WKNavigation!,
            withError error: Error
        ) {
            handleLoadError(error)
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            publishFailure()
        }

        private func handleLoadError(_ error: Error) {
            let nsError = error as NSError
            if nsError.domain == NSURLErrorDomain,
               nsError.code == NSURLErrorCancelled {
                return
            }
            publishFailure()
        }
    }
}

private enum UniWebViewBridge {
    static let messageHandlerName = "uni"

    /// Compatibility for H5 pages using DCloud's uni.webview.js inside WKWebView.
    static let compatibilityScript = """
    (function () {
      if (window.__xswUniBridgeInstalled) return;
      window.__xswUniBridgeInstalled = true;

      function send(payload) {
        if (payload == null) return;
        try {
          window.webkit.messageHandlers.uni.postMessage(payload);
        } catch (error) {}
      }

      window.__uniapp_x_postMessage = send;
      window.__dcloud_weex_postMessage = send;
      window.__uniapp_x_ = window.__uniapp_x_ || {};
      window.__uniapp_x_.postMessage = function (payload) {
        if (typeof payload === "string") {
          try {
            payload = JSON.parse(payload);
          } catch (error) {
            return;
          }
        }
        send(payload);
      };
      window.__uniapp_x_postMessageToService = function () {};
      window.__uniapp_x_.postMessageToService = function () {};

      window.addEventListener("message", function (event) {
        var payload = event && event.data;
        if (payload && payload.type === "WEB_INVOKE_APPSERVICE") {
          send(payload);
        }
      }, false);
    })();
    """

    nonisolated static func payload(from body: Any) -> [String: Any]? {
        extractPayload(body)
    }

    nonisolated private static func extractPayload(_ value: Any) -> [String: Any]? {
        if let text = value as? String,
           let data = text.data(using: .utf8),
           let object = try? JSONSerialization.jsonObject(with: data) {
            return extractPayload(object)
        }

        if let array = value as? [Any] {
            return array.lazy.compactMap(extractPayload).first
        }

        guard let dictionary = value as? [String: Any] else {
            return nil
        }

        if let action = dictionary["action"] as? String {
            return action == "three" ? dictionary : nil
        }

        if let argument = dictionary["arg"] {
            if let argumentDictionary = argument as? [String: Any],
               let nested = argumentDictionary["data"] {
                return extractPayload(nested)
            }
            if let nested = extractPayload(argument) {
                return nested
            }
        }

        if let data = dictionary["data"] {
            if let nested = extractPayload(data) {
                return nested
            }
        }

        return nil
    }
}
