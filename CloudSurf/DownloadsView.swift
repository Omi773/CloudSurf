import SwiftUI

struct DownloadsView: View {
    @EnvironmentObject private var browser: BrowserStore
    @StateObject private var drive = GoogleDriveService.shared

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
                                if item.status.localizedCaseInsensitiveContains("upload failed"), item.fileURL != nil {
                                    Button("Retry upload") { retryUpload(item) }
                                        .font(.caption.weight(.semibold))
                                        .disabled(!drive.isSignedIn)
                                }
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

    private func retryUpload(_ item: DownloadRecord) {
        guard let fileURL = item.fileURL else { return }
        browser.updateDownload(item.id, status: "Uploading to Google Drive…")
        Task { @MainActor in
            do {
                try await drive.upload(
                    fileURL: fileURL,
                    fileName: item.fileName,
                    parentID: browser.selectedDriveFolderID
                )
                try? FileManager.default.removeItem(at: fileURL)
                browser.setDownloadFileURL(item.id, url: nil)
                browser.updateDownload(item.id, status: "Uploaded to Google Drive")
            } catch {
                browser.updateDownload(item.id, status: "Upload failed: \(error.localizedDescription)")
            }
        }
    }
}
