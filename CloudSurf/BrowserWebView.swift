import SwiftUI
import WebKit

struct BrowserWebView: UIViewRepresentable {
    @EnvironmentObject private var browser: BrowserStore
    let initialURL: URL?

    func makeCoordinator() -> Coordinator { Coordinator(browser: browser) }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.navigationDelegate = context.coordinator
        view.uiDelegate = context.coordinator
        view.allowsBackForwardNavigationGestures = true
        context.coordinator.webView = view
        if let initialURL { view.load(URLRequest(url: initialURL)) }
        return view
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        if let url = initialURL, webView.url?.absoluteString != url.absoluteString,
           browser.address == url.absoluteString {
            if webView.url == nil { webView.load(URLRequest(url: url)) }
        }
        webView.pageZoom = browser.pageZoom / 100
        webView.customUserAgent = browser.desktopMode
            ? "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15"
            : nil
        context.coordinator.webView = webView
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        let browser: BrowserStore
        weak var webView: WKWebView?

        init(browser: BrowserStore) { self.browser = browser }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            Task { @MainActor in browser.isLoading = true; browser.progress = 0.1 }
        }

        func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
            Task { @MainActor in
                browser.currentURL = webView.url
                browser.address = webView.url?.absoluteString ?? browser.address
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            Task { @MainActor in
                browser.isLoading = false
                browser.progress = 1
                if let url = webView.url { browser.recordVisit(url: url, title: webView.title ?? "") }
                browser.canGoBack = webView.canGoBack
                browser.canGoForward = webView.canGoForward
            }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            Task { @MainActor in browser.isLoading = false }
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            Task { @MainActor in browser.isLoading = false }
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            decisionHandler(navigationAction.shouldPerformDownload ? .download : .allow)
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse,
                     decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
            decisionHandler(navigationResponse.canShowMIMEType ? .allow : .download)
        }
    }
}
