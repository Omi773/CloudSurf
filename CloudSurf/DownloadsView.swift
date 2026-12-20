import SwiftUI

struct DownloadsView: View {
    @EnvironmentObject private var browser: BrowserStore

    var body: some View {
        NavigationStack {
            Group {
                if browser.downloads.isEmpty {
                    ContentUnavailableView {
                        Label("No Downloads Yet", systemImage: "arrow.down.circle")
                    } description: {
                        Text("Downloaded files will appear here. Choose Google Drive or On My iPhone in Settings.")
                    } actions: {
                        Button("Download settings") { browser.showSettings = true }
                            .buttonStyle(.borderedProminent)
                    }
                } else {
                    List(browser.downloads) { item in
                        HStack(spacing: 12) {
                            Image(systemName: item.status.localizedCaseInsensitiveContains("failed") ? "exclamationmark.circle" : "doc")
                                .foregroundStyle(.secondary)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.fileName).lineLimit(1)
                                Text(item.status).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if item.status.contains("Uploading") || item.status == "Preparing…" {
                                ProgressView()
                            } else if item.status == "Uploaded to Google Drive" || item.status == "Saved on iPhone" {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .navigationTitle("Downloads")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { browser.showDownloads = false }
                }
            }
        }
    }
}
