import SwiftUI
import WebKit

struct BrowserWebView: UIViewRepresentable {
    @EnvironmentObject private var browser: BrowserStore
    @ObservedObject private var adGuard = AdGuardFilterService.shared
    @Binding var requestedURL: URL?
    let fallbackURL: URL?
    let tabID: UUID

    func makeCoordinator() -> Coordinator { Coordinator(browser: browser, tabID: tabID) }

    func makeUIView(context: Context) -> WKWebView {
        let view: WKWebView
        if let existing = browser.webView(for: tabID) {
            view = existing
        } else {
            let configuration = WKWebViewConfiguration()
            configuration.allowsInlineMediaPlayback = true
            configuration.defaultWebpagePreferences.allowsContentJavaScript = true
            view = WKWebView(frame: .zero, configuration: configuration)
            browser.storeWebView(view, for: tabID)
        }
        view.navigationDelegate = context.coordinator
        view.uiDelegate = context.coordinator
        view.allowsBackForwardNavigationGestures = true
        context.coordinator.webView = view
        browser.webView = view
        context.coordinator.lastRequestedURL = view.url
        context.coordinator.updateUserScripts(view, host: view.url?.host ?? requestedURL?.host ?? fallbackURL?.host)
        if view.url == nil, let url = requestedURL ?? fallbackURL {
            context.coordinator.lastRequestedURL = url
            view.load(URLRequest(url: url))
        }
        return view
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        browser.webView = webView
        if let url = requestedURL, url != context.coordinator.lastRequestedURL {
            context.coordinator.lastRequestedURL = url
            webView.load(URLRequest(url: url))
        }
        webView.pageZoom = browser.pageZoom / 100
        webView.customUserAgent = browser.desktopMode
            ? "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15"
            : nil
        context.coordinator.updateWebsiteAppearance(webView)
        context.coordinator.updateContentBlocking(webView)
        context.coordinator.updateUserScripts(webView, host: webView.url?.host ?? requestedURL?.host ?? fallbackURL?.host)
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate {
        let browser: BrowserStore
        let tabID: UUID
        weak var webView: WKWebView?
        var lastRequestedURL: URL?
        private var lastDarkMode: Bool?
        private var contentBlockingState: Bool?
        private var contentRuleList: WKContentRuleList?
        private var adGuardRuleList: WKContentRuleList?
        private var adGuardRevision = -1
        private var userScriptSignature: String?
        private var downloadIDs: [ObjectIdentifier: UUID] = [:]
        private var downloadLocations: [ObjectIdentifier: URL] = [:]

        init(browser: BrowserStore, tabID: UUID) { self.browser = browser; self.tabID = tabID }

        func updateContentBlocking(_ webView: WKWebView) {
            let filterService = AdGuardFilterService.shared
            guard contentBlockingState != browser.adBlockingEnabled ||
                    adGuardRevision != filterService.revision else { return }
            contentBlockingState = browser.adBlockingEnabled
            adGuardRevision = filterService.revision
            let controller = webView.configuration.userContentController
            if let contentRuleList {
                controller.remove(contentRuleList)
                self.contentRuleList = nil
            }
            if let adGuardRuleList {
                controller.remove(adGuardRuleList)
                self.adGuardRuleList = nil
            }
            guard browser.adBlockingEnabled else { return }
            if let list = filterService.ruleList {
                adGuardRuleList = list
                controller.add(list)
            }

            let rules = """
            [
              {
                "trigger": {
                  "url-filter": ".*",
                  "if-domain": [
                    "doubleclick.net", "*.doubleclick.net",
                    "googlesyndication.com", "*.googlesyndication.com",
                    "googleadservices.com", "*.googleadservices.com",
                    "adservice.google.com", "*.adservice.google.com",
                    "adnxs.com", "*.adnxs.com",
                    "taboola.com", "*.taboola.com",
                    "outbrain.com", "*.outbrain.com",
                    "scorecardresearch.com", "*.scorecardresearch.com",
                    "hotjar.com", "*.hotjar.com",
                    "google-analytics.com", "*.google-analytics.com"
                  ],
                  "resource-type": ["script", "image", "style-sheet", "font", "media", "raw", "popup"]
                },
                "action": { "type": "block" }
              }
            ]
            """
            WKContentRuleListStore.default().compileContentRuleList(
                forIdentifier: "CloudSurfBasicAdAndTrackerRules",
                encodedContentRuleList: rules
            ) { [weak self, weak webView] list, _ in
                guard let self, let webView, let list, self.browser.adBlockingEnabled else { return }
                self.contentRuleList = list
                webView.configuration.userContentController.add(list)
            }
        }

        func updateUserScripts(_ webView: WKWebView, host: String?) {
            let scripts = browser.userScripts.filter { $0.isEnabled && $0.matches(host: host) }
            let signature = scripts.map { "\($0.id.uuidString):\($0.source)" }.joined(separator: "\n--CLOUDSURF-SCRIPT--\n")
            guard signature != userScriptSignature else { return }
            let controller = webView.configuration.userContentController
            controller.removeAllUserScripts()
            for script in scripts {
                controller.addUserScript(WKUserScript(
                    source: script.source,
                    injectionTime: .atDocumentEnd,
                    forMainFrameOnly: true
                ))
            }
            userScriptSignature = signature
        }

        func updateWebsiteAppearance(_ webView: WKWebView) {
            guard lastDarkMode != browser.forceWebsiteDarkMode else { return }
            lastDarkMode = browser.forceWebsiteDarkMode
            let enabled = browser.forceWebsiteDarkMode
            let script = """
            (() => {
              const id = 'cloudsurf-forced-dark-mode';
              let style = document.getElementById(id);
              if (\(enabled ? "true" : "false")) {
                if (!style) {
                  style = document.createElement('style');
                  style.id = id;
                  style.textContent = 'html{filter:invert(1) hue-rotate(180deg)!important;background:#111!important} img,video,iframe,canvas,picture,svg{filter:invert(1) hue-rotate(180deg)!important}';
                  (document.head || document.documentElement).appendChild(style);
                }
              } else if (style) { style.remove(); }
            })();
            """
            webView.evaluateJavaScript(script)
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            Task { @MainActor in
                browser.updateTab(tabID, isLoading: true)
                if tabID == browser.activeTabID { browser.progress = 0.1 }
            }
        }

        func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
            Task { @MainActor in
                browser.updateTab(tabID, url: webView.url, title: webView.title)
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            Task { @MainActor in
                if tabID == browser.activeTabID { browser.progress = 1 }
                if let url = webView.url { browser.recordVisit(url: url, title: webView.title ?? "", tabID: tabID) }
                browser.updateTab(tabID, isLoading: false, canGoBack: webView.canGoBack, canGoForward: webView.canGoForward)
                updateWebsiteAppearance(webView)
            }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            Task { @MainActor in
                browser.updateTab(tabID, isLoading: false)
                if tabID == browser.activeTabID { browser.progress = 0 }
            }
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            Task { @MainActor in
                browser.updateTab(tabID, isLoading: false)
                if tabID == browser.activeTabID { browser.progress = 0 }
            }
        }

        func webView(_ webView: WKWebView,
                     requestMediaCapturePermissionFor origin: WKSecurityOrigin,
                     initiatedByFrame frame: WKFrameInfo,
                     type: WKMediaCaptureType,
                     decisionHandler: @escaping @MainActor @Sendable (WKPermissionDecision) -> Void) {
            let permission: SitePermission
            switch type {
            case .camera:
                permission = browser.permission(for: origin.host, kind: "camera", fallback: browser.cameraPermission)
            case .microphone:
                permission = browser.permission(for: origin.host, kind: "microphone", fallback: browser.microphonePermission)
            case .cameraAndMicrophone:
                let camera = browser.permission(for: origin.host, kind: "camera", fallback: browser.cameraPermission)
                let microphone = browser.permission(for: origin.host, kind: "microphone", fallback: browser.microphonePermission)
                if camera == .block || microphone == .block {
                    permission = .block
                } else if camera == .allow && microphone == .allow {
                    permission = .allow
                } else {
                    permission = .ask
                }
            @unknown default:
                permission = .ask
            }
            switch permission {
            case .allow: decisionHandler(.grant)
            case .block: decisionHandler(.deny)
            case .ask: decisionHandler(.prompt)
            }
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void) {
            decisionHandler(navigationAction.shouldPerformDownload ? .download : .allow)
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse,
                     decisionHandler: @escaping @MainActor @Sendable (WKNavigationResponsePolicy) -> Void) {
            decisionHandler(navigationResponse.canShowMIMEType ? .allow : .download)
        }

        func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
            download.delegate = self
        }

        func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
            download.delegate = self
        }

        func download(_ download: WKDownload, decideDestinationUsing response: URLResponse,
                      suggestedFilename: String,
                      completionHandler: @escaping @MainActor @Sendable (URL?) -> Void) {
            completionHandler(prepareDownloadDestination(download, suggestedFilename: suggestedFilename))
        }

        private func prepareDownloadDestination(_ download: WKDownload, suggestedFilename: String) -> URL? {
            let safeName = URL(fileURLWithPath: suggestedFilename).lastPathComponent
            let fileName = safeName.isEmpty ? "download-\(UUID().uuidString)" : safeName
            let id = browser.addDownload(fileName: fileName)
            if browser.downloadDestination != "On My iPhone" && !GoogleDriveService.shared.isSignedIn {
                browser.updateDownload(id, status: "Connect Google Drive in Settings before downloading.")
                return nil
            }
            let directory: URL
            if browser.downloadDestination == "On My iPhone" {
                directory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            } else {
                directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                    .appendingPathComponent("CloudSurfPendingUploads", isDirectory: true)
            }
            do {
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                if browser.downloadDestination != "On My iPhone" {
                    var values = URLResourceValues()
                    values.isExcludedFromBackup = true
                    var pendingDirectory = directory
                    try? pendingDirectory.setResourceValues(values)
                }
                var destination = directory.appendingPathComponent(fileName)
                var suffix = 2
                while FileManager.default.fileExists(atPath: destination.path) {
                    let base = (fileName as NSString).deletingPathExtension
                    let ext = (fileName as NSString).pathExtension
                    let candidate = ext.isEmpty ? "\(base) (\(suffix))" : "\(base) (\(suffix)).\(ext)"
                    destination = directory.appendingPathComponent(candidate)
                    suffix += 1
                }
                let key = ObjectIdentifier(download)
                downloadIDs[key] = id
                downloadLocations[key] = destination
                browser.setDownloadFileURL(id, url: destination)
                return destination
            } catch {
                browser.updateDownload(id, status: "Failed: \(error.localizedDescription)")
                return nil
            }
        }

        func downloadDidFinish(_ download: WKDownload) {
            let key = ObjectIdentifier(download)
            guard let id = downloadIDs.removeValue(forKey: key),
                  let fileURL = downloadLocations.removeValue(forKey: key) else { return }
            if browser.downloadDestination == "On My iPhone" {
                browser.updateDownload(id, status: "Saved on iPhone")
                return
            }
            browser.updateDownload(id, status: "Uploading to Google Drive…")
            Task { @MainActor in
                do {
                    try await GoogleDriveService.shared.upload(
                        fileURL: fileURL,
                        fileName: fileURL.lastPathComponent,
                        parentID: browser.selectedDriveFolderID
                    )
                    try? FileManager.default.removeItem(at: fileURL)
                    browser.setDownloadFileURL(id, url: nil)
                    browser.updateDownload(id, status: "Uploaded to Google Drive")
                } catch {
                    browser.updateDownload(id, status: "Upload failed: \(error.localizedDescription)")
                }
            }
        }

        func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
            let key = ObjectIdentifier(download)
            if let id = downloadIDs.removeValue(forKey: key) {
                downloadLocations.removeValue(forKey: key)
                browser.updateDownload(id, status: "Failed: \(error.localizedDescription)")
            }
        }
    }
}
