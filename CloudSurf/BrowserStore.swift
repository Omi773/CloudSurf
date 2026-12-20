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

struct DownloadRecord: Identifiable, Equatable {
    let id: UUID
    var fileName: String
    var status: String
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
    @Published var appearance: BrowserAppearance = .system
    @Published var forceWebsiteDarkMode = false
    @Published var desktopMode = false
    @Published var pageZoom = 100.0
    @Published var adBlockingEnabled = true
    @Published var downloadDestination = "Google Drive"
    @Published var selectedDriveFolderName = "My Drive"
    @Published var selectedDriveFolderID = "root"
    @Published var microphonePermission: SitePermission = .ask
    @Published var cameraPermission: SitePermission = .ask
    @Published var locationPermission: SitePermission = .ask
    @Published var history: [BrowserRecord] = []
    @Published var bookmarks: [BrowserRecord] = []
    @Published var downloads: [DownloadRecord] = []

    private let defaults = UserDefaults.standard

    init() {
        if let data = defaults.data(forKey: "cloudsurf.bookmarks"),
           let records = try? JSONDecoder().decode([BrowserRecord].self, from: data) {
            bookmarks = records
        }
        if let data = defaults.data(forKey: "cloudsurf.history"),
           let records = try? JSONDecoder().decode([BrowserRecord].self, from: data) {
            history = records
        }
    }

    func navigate(to rawValue: String) -> URL? {
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let candidate = trimmed.contains("://") ? trimmed : (trimmed.contains(".") && !trimmed.contains(" ") ? "https://\(trimmed)" : "https://www.google.com/search?q=\(trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")")
        guard let url = URL(string: candidate) else { return nil }
        address = url.absoluteString
        return url
    }

    func recordVisit(url: URL, title: String) {
        let record = BrowserRecord(title: title.isEmpty ? url.host ?? url.absoluteString : title, url: url)
        history.insert(record, at: 0)
        history = Array(history.prefix(500))
        if let data = try? JSONEncoder().encode(history) {
            defaults.set(data, forKey: "cloudsurf.history")
        }
        currentURL = url
        currentTitle = record.title
        address = url.absoluteString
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

    func isBookmarked(_ url: URL?) -> Bool {
        guard let url else { return false }
        return bookmarks.contains { $0.url == url }
    }
}
