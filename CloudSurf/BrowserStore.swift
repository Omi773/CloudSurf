import SwiftUI
import WebKit

enum BrowserAppearance: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

enum SitePermission: String, CaseIterable, Identifiable {
    case ask, allow, block
    var id: String { rawValue }
}

struct BrowserUserScript: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var name: String
    var domains: String
    var source: String
    var isEnabled: Bool = true

    func matches(host: String?) -> Bool {
        guard let host = host?.lowercased(), !host.isEmpty else { return false }
        let allowedDomains = domains.split(separator: ",").map {
            String($0).trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        }.filter { !$0.isEmpty }
        return allowedDomains.contains { domain in
            let normalized = domain.hasPrefix("*.") ? String(domain.dropFirst(2)) : domain
            return host == normalized || host.hasSuffix("." + normalized)
        }
    }
}

struct BrowserTab: Codable, Identifiable, Equatable {
    let id: UUID
    var title: String
    var url: URL
    var isLoading = false
    var canGoBack = false
    var canGoForward = false
}

struct DownloadRecord: Codable, Identifiable, Equatable {
    let id: UUID
    var fileName: String
    var status: String
    var fileURL: URL?
    var date: Date = Date()
}

struct BrowserRecord: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var url: URL
    var date = Date()
}

@MainActor
final class BrowserStore: ObservableObject {
    weak var webView: WKWebView?
    @Published var address = "https://www.google.com"
    @Published var currentTitle = "New Tab"
    @Published var currentURL: URL?
    @Published var isLoading = false
    @Published var progress = 0.0
    @Published var canGoBack = false
    @Published var canGoForward = false
    @Published var showSettings = false
    @Published var showBookmarks = false
    @Published var showHistory = false
    @Published var showDownloads = false
    @Published var appearance: BrowserAppearance = .system { didSet { defaults.set(appearance.rawValue, forKey: "cloudsurf.appearance") } }
    @Published var forceWebsiteDarkMode = false { didSet { defaults.set(forceWebsiteDarkMode, forKey: "cloudsurf.forceDark") } }
    @Published var desktopMode = false { didSet { defaults.set(desktopMode, forKey: "cloudsurf.desktopMode") } }
    @Published var pageZoom = 100.0 { didSet { defaults.set(pageZoom, forKey: "cloudsurf.pageZoom") } }
    @Published var adBlockingEnabled = true { didSet { defaults.set(adBlockingEnabled, forKey: "cloudsurf.adBlocking") } }
    @Published var downloadDestination = "Google Drive" { didSet { defaults.set(downloadDestination, forKey: "cloudsurf.downloadDestination") } }
    @Published var selectedDriveFolderName = "My Drive" { didSet { defaults.set(selectedDriveFolderName, forKey: "cloudsurf.driveFolderName") } }
    @Published var selectedDriveFolderID = "root" { didSet { defaults.set(selectedDriveFolderID, forKey: "cloudsurf.driveFolderID") } }
    @Published var microphonePermission: SitePermission = .ask { didSet { defaults.set(microphonePermission.rawValue, forKey: "cloudsurf.microphonePermission") } }
    @Published var cameraPermission: SitePermission = .ask { didSet { defaults.set(cameraPermission.rawValue, forKey: "cloudsurf.cameraPermission") } }
    @Published var locationPermission: SitePermission = .ask { didSet { defaults.set(locationPermission.rawValue, forKey: "cloudsurf.locationPermission") } }
    @Published var sitePermissions: [String: [String: String]] = [:] {
        didSet { if let data = try? JSONEncoder().encode(sitePermissions) { defaults.set(data, forKey: "cloudsurf.sitePermissions") } }
    }
    @Published var userScripts: [BrowserUserScript] = [] {
        didSet { if let data = try? JSONEncoder().encode(userScripts) { defaults.set(data, forKey: "cloudsurf.userScripts") } }
    }
    @Published var history: [BrowserRecord] = []
    @Published var bookmarks: [BrowserRecord] = []
    @Published var downloads: [DownloadRecord] = [] { didSet { if let data = try? JSONEncoder().encode(downloads) { defaults.set(data, forKey: "cloudsurf.downloads") } } }
    @Published var tabs: [BrowserTab] = [] { didSet { if let data = try? JSONEncoder().encode(tabs) { defaults.set(data, forKey: "cloudsurf.tabs") } } }
    @Published var activeTabID = UUID() { didSet { defaults.set(activeTabID.uuidString, forKey: "cloudsurf.activeTabID") } }

    private var webViews: [UUID: WKWebView] = [:]

    private let defaults = UserDefaults.standard

    init() {
        if let data = defaults.data(forKey: "cloudsurf.tabs"),
           let savedTabs = try? JSONDecoder().decode([BrowserTab].self, from: data),
           !savedTabs.isEmpty {
            tabs = savedTabs
            let savedID = UUID(uuidString: defaults.string(forKey: "cloudsurf.activeTabID") ?? "")
            activeTabID = savedTabs.first(where: { $0.id == savedID })?.id ?? savedTabs[0].id
            if let active = savedTabs.first(where: { $0.id == activeTabID }) {
                address = active.url.absoluteString
                currentURL = active.url
                currentTitle = active.title
            }
        } else {
            let initialTab = BrowserTab(id: UUID(), title: "New Tab", url: URL(string: "https://www.google.com")!)
            tabs = [initialTab]
            activeTabID = initialTab.id
        }
        appearance = BrowserAppearance(rawValue: defaults.string(forKey: "cloudsurf.appearance") ?? "system") ?? .system
        forceWebsiteDarkMode = defaults.bool(forKey: "cloudsurf.forceDark")
        desktopMode = defaults.bool(forKey: "cloudsurf.desktopMode")
        pageZoom = defaults.object(forKey: "cloudsurf.pageZoom") as? Double ?? 100
        adBlockingEnabled = defaults.object(forKey: "cloudsurf.adBlocking") as? Bool ?? true
        downloadDestination = defaults.string(forKey: "cloudsurf.downloadDestination") ?? "Google Drive"
        selectedDriveFolderName = defaults.string(forKey: "cloudsurf.driveFolderName") ?? "My Drive"
        selectedDriveFolderID = defaults.string(forKey: "cloudsurf.driveFolderID") ?? "root"
        microphonePermission = SitePermission(rawValue: defaults.string(forKey: "cloudsurf.microphonePermission") ?? "ask") ?? .ask
        cameraPermission = SitePermission(rawValue: defaults.string(forKey: "cloudsurf.cameraPermission") ?? "ask") ?? .ask
        locationPermission = SitePermission(rawValue: defaults.string(forKey: "cloudsurf.locationPermission") ?? "ask") ?? .ask
        if let data = defaults.data(forKey: "cloudsurf.sitePermissions"),
           let saved = try? JSONDecoder().decode([String: [String: String]].self, from: data) {
            sitePermissions = saved
        }
        if let data = defaults.data(forKey: "cloudsurf.userScripts"),
           let saved = try? JSONDecoder().decode([BrowserUserScript].self, from: data) {
            userScripts = saved
        }
        if let data = defaults.data(forKey: "cloudsurf.bookmarks"),
           let records = try? JSONDecoder().decode([BrowserRecord].self, from: data) {
            bookmarks = records
        }
        if let data = defaults.data(forKey: "cloudsurf.history"),
           let records = try? JSONDecoder().decode([BrowserRecord].self, from: data) {
            history = records
        }
        if let data = defaults.data(forKey: "cloudsurf.downloads"),
           let records = try? JSONDecoder().decode([DownloadRecord].self, from: data) {
            downloads = records
        }
    }

    func webView(for tabID: UUID) -> WKWebView? {
        webViews[tabID]
    }

    func storeWebView(_ webView: WKWebView, for tabID: UUID) {
        webViews[tabID] = webView
        if tabID == activeTabID { self.webView = webView }
    }

    @discardableResult
    func addTab(url: URL = URL(string: "https://www.google.com")!) -> UUID {
        let tab = BrowserTab(id: UUID(), title: "New Tab", url: url)
        tabs.append(tab)
        selectTab(tab.id)
        return tab.id
    }

    func selectTab(_ id: UUID) {
        guard let tab = tabs.first(where: { $0.id == id }) else { return }
        activeTabID = id
        address = tab.url.absoluteString
        currentURL = tab.url
        currentTitle = tab.title
        isLoading = tab.isLoading
        canGoBack = tab.canGoBack
        canGoForward = tab.canGoForward
        progress = tab.isLoading ? 0.1 : 0
        webView = webViews[id]
    }

    func updateTab(_ id: UUID, url: URL? = nil, title: String? = nil,
                   isLoading: Bool? = nil, canGoBack: Bool? = nil, canGoForward: Bool? = nil) {
        guard let index = tabs.firstIndex(where: { $0.id == id }) else { return }
        if let url { tabs[index].url = url }
        if let title, !title.isEmpty { tabs[index].title = title }
        if let isLoading { tabs[index].isLoading = isLoading }
        if let canGoBack { tabs[index].canGoBack = canGoBack }
        if let canGoForward { tabs[index].canGoForward = canGoForward }
        if id == activeTabID {
            if let url { address = url.absoluteString; currentURL = url }
            if let title, !title.isEmpty { currentTitle = title }
            if let isLoading { self.isLoading = isLoading }
            if let canGoBack { self.canGoBack = canGoBack }
            if let canGoForward { self.canGoForward = canGoForward }
        }
    }

    func closeTab(_ id: UUID) {
        guard tabs.contains(where: { $0.id == id }) else { return }
        if tabs.count == 1 {
            webViews.removeValue(forKey: id)
            let replacement = BrowserTab(id: UUID(), title: "New Tab", url: URL(string: "https://www.google.com")!)
            tabs = [replacement]
            selectTab(replacement.id)
            return
        }
        tabs.removeAll { $0.id == id }
        webViews.removeValue(forKey: id)
        if activeTabID == id, let next = tabs.first { selectTab(next.id) }
    }

    func navigate(to rawValue: String) -> URL? {
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let url: URL
        if trimmed.contains("://") {
            guard let candidate = URL(string: trimmed),
                  ["http", "https"].contains(candidate.scheme?.lowercased() ?? ""),
                  candidate.host != nil else { return nil }
            url = candidate
        } else if trimmed.contains(" ") || !trimmed.contains(".") {
            var components = URLComponents()
            components.scheme = "https"
            components.host = "www.google.com"
            components.path = "/search"
            components.queryItems = [URLQueryItem(name: "q", value: trimmed)]
            guard let searchURL = components.url else { return nil }
            url = searchURL
        } else {
            guard let candidate = URL(string: "https://\(trimmed)"),
                  candidate.host != nil else { return nil }
            url = candidate
        }

        address = url.absoluteString
        updateTab(activeTabID, url: url)
        return url
    }

    func recordVisit(url: URL, title: String, tabID: UUID) {
        let record = BrowserRecord(title: title.isEmpty ? url.host ?? url.absoluteString : title, url: url)
        history.insert(record, at: 0)
        history = Array(history.prefix(500))
        if let data = try? JSONEncoder().encode(history) {
            defaults.set(data, forKey: "cloudsurf.history")
        }
        updateTab(tabID, url: url, title: record.title, isLoading: false,
                  canGoBack: webViews[tabID]?.canGoBack, canGoForward: webViews[tabID]?.canGoForward)
        if tabID == activeTabID {
            currentURL = url
            currentTitle = record.title
            address = url.absoluteString
        }
    }

    func toggleBookmark() {
        guard let url = currentURL else { return }
        if let index = bookmarks.firstIndex(where: { $0.url == url }) {
            bookmarks.remove(at: index)
        } else {
            bookmarks.insert(BrowserRecord(title: currentTitle, url: url), at: 0)
        }
        if let data = try? JSONEncoder().encode(bookmarks) {
            defaults.set(data, forKey: "cloudsurf.bookmarks")
        }
    }

    func addDownload(fileName: String, status: String = "Preparing…") -> UUID {
        let id = UUID()
        downloads.insert(DownloadRecord(id: id, fileName: fileName, status: status), at: 0)
        return id
    }

    func updateDownload(_ id: UUID, status: String) {
        guard let index = downloads.firstIndex(where: { $0.id == id }) else { return }
        downloads[index].status = status
    }

    func setDownloadFileURL(_ id: UUID, url: URL?) {
        guard let index = downloads.firstIndex(where: { $0.id == id }) else { return }
        downloads[index].fileURL = url
    }

    func permission(for host: String?, kind: String, fallback: SitePermission) -> SitePermission {
        guard let host = host?.lowercased(), let raw = sitePermissions[host]?[kind],
              let value = SitePermission(rawValue: raw) else { return fallback }
        return value
    }

    func setPermission(_ permission: SitePermission, for host: String, kind: String) {
        let normalizedHost = host.lowercased()
        var values = sitePermissions[normalizedHost] ?? [:]
        values[kind] = permission.rawValue
        sitePermissions[normalizedHost] = values
    }

    func addUserScript(name: String, domains: String, source: String) {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanDomains = domains.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanSource = source.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty, !cleanDomains.isEmpty, !cleanSource.isEmpty else { return }
        userScripts.append(BrowserUserScript(name: cleanName, domains: cleanDomains, source: cleanSource))
    }

    func setUserScriptEnabled(_ id: UUID, enabled: Bool) {
        guard let index = userScripts.firstIndex(where: { $0.id == id }) else { return }
        userScripts[index].isEnabled = enabled
    }

    func removeUserScript(_ id: UUID) {
        userScripts.removeAll { $0.id == id }
    }

    func isBookmarked(_ url: URL?) -> Bool {
        guard let url else { return false }
        return bookmarks.contains { $0.url == url }
    }
}
