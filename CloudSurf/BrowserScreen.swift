import SwiftUI
import WebKit

struct BrowserScreen: View {
    @EnvironmentObject private var browser: BrowserStore
    @State private var addressInput = ""
    @State private var requestedURL: URL?
    @FocusState private var addressFocused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                addressBar
                if browser.isLoading {
                    ProgressView(value: browser.progress).tint(.primary).padding(.horizontal, 12)
                }
                BrowserWebView(requestedURL: $requestedURL, fallbackURL: URL(string: browser.address), tabID: browser.activeTabID)
                    .id(browser.activeTabID)
                    .environmentObject(browser)
                    .ignoresSafeArea(edges: .bottom)
                bottomBar
            }
            .background(Color(uiColor: .systemBackground))
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $browser.showSettings) { BrowserSettingsView().environmentObject(browser) }
            .sheet(isPresented: $browser.showBookmarks) { RecordsListView(title: "Bookmarks", records: browser.bookmarks) { openRecord($0) } }
            .sheet(isPresented: $browser.showHistory) { RecordsListView(title: "History", records: browser.history) { openRecord($0) } }
            .sheet(isPresented: $browser.showDownloads) { DownloadsView().environmentObject(browser) }
            .onAppear {
                addressInput = browser.address
                requestedURL = URL(string: browser.address)
            }
            .onChange(of: browser.address) { _, newValue in
                addressInput = newValue
            }
            .onChange(of: browser.activeTabID) { _, _ in
                addressInput = browser.address
                requestedURL = URL(string: browser.address)
            }
        }
    }

    private var addressBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "shield.lefthalf.filled").foregroundStyle(.secondary)
            TextField("Search or enter address", text: $addressInput)
                .textInputAutocapitalization(.never)
                .keyboardType(.URL)
                .autocorrectionDisabled()
                .focused($addressFocused)
                .submitLabel(.go)
                .onSubmit { loadAddress() }
            Button {
                if browser.isLoading { browser.webView?.stopLoading() }
                else { browser.webView?.reload() }
            } label: {
                Image(systemName: browser.isLoading ? "xmark" : "arrow.clockwise")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Color(uiColor: .secondarySystemBackground), in: Capsule())
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var bottomBar: some View {
        HStack {
            Button { browser.webView?.goBack() } label: {
                Image(systemName: "chevron.left")
            }.disabled(!browser.canGoBack)
            Spacer()
            Button { browser.webView?.goForward() } label: {
                Image(systemName: "chevron.right")
            }.disabled(!browser.canGoForward)
            Spacer()
            Button { browser.toggleBookmark() } label: {
                Image(systemName: browser.isBookmarked(browser.currentURL) ? "bookmark.fill" : "bookmark")
            }
            Spacer()
            Button { browser.showDownloads = true } label: { Image(systemName: "arrow.down.circle") }
            Spacer()
            Menu {
                Button("New Tab", systemImage: "plus.square") { browser.addTab() }
                ForEach(browser.tabs) { tab in
                    Button {
                        browser.selectTab(tab.id)
                    } label: {
                        Label(tab.title, systemImage: tab.id == browser.activeTabID ? "checkmark.circle.fill" : "globe")
                    }
                }
                Button("Close Current Tab", systemImage: "xmark.square", role: .destructive) {
                    browser.closeTab(browser.activeTabID)
                }
                Button("History", systemImage: "clock") { browser.showHistory = true }
                Button("Bookmarks", systemImage: "book") { browser.showBookmarks = true }
                Button("Downloads", systemImage: "arrow.down.circle") { browser.showDownloads = true }
                Button("Settings", systemImage: "gearshape") { browser.showSettings = true }
                Button("Reload", systemImage: "arrow.clockwise") { browser.webView?.reload() }
            } label: { Image(systemName: "ellipsis") }
        }
        .font(.system(size: 18, weight: .medium))
        .buttonStyle(.plain)
        .padding(.horizontal, 26)
        .padding(.top, 13)
        .padding(.bottom, 26)
        .background(.ultraThinMaterial)
    }

    private func openRecord(_ record: BrowserRecord) {
        browser.address = record.url.absoluteString
        requestedURL = record.url
        addressInput = record.url.absoluteString
    }

    private func loadAddress() {
        guard let url = browser.navigate(to: addressInput) else { return }
        requestedURL = url
        addressFocused = false
    }
}

struct RecordsListView: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    let records: [BrowserRecord]
    let onSelect: (BrowserRecord) -> Void

    var body: some View {
        NavigationStack {
            List(records) { record in
                Button {
                    onSelect(record)
                    dismiss()
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(record.title).font(.headline).lineLimit(1)
                        Text(record.url.absoluteString).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
