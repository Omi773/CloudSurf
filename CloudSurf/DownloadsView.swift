import SwiftUI

struct DownloadsView: View {
    @EnvironmentObject private var browser: BrowserStore
    var body: some View {
        NavigationStack {
            ContentUnavailableView {
                Label("No Downloads Yet", systemImage: "arrow.down.circle")
            } description: {
                Text("Files you download will appear here. Choose Google Drive or On My iPhone in Settings.")
            } actions: {
                Button("Download settings") { browser.showSettings = true }
                    .buttonStyle(.borderedProminent)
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
