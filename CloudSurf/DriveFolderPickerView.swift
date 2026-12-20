import SwiftUI

struct DriveFolderPickerView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var drive = GoogleDriveService.shared
    let parentID: String
    let parentName: String = "My Drive"
    let onSelect: (DriveFolder) -> Void
    @State private var folders: [DriveFolder] = []
    @State private var isLoading = true
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    ProgressView("Loading Google Drive folders…")
                } else if let errorMessage {
                    ContentUnavailableView("Couldn't load folders", systemImage: "icloud.slash",
                                           description: Text(errorMessage))
                } else if folders.isEmpty {
                    ContentUnavailableView("No folders", systemImage: "folder",
                                           description: Text("There are no folders in this location."))
                } else {
                    List {
                        ForEach(folders) { folder in
                        HStack {
                            Button {
                                onSelect(folder)
                                dismiss()
                            } label: {
                                Label(folder.name, systemImage: "folder.fill")
                                    .foregroundStyle(.primary)
                            }
                            Spacer()
                            NavigationLink {
                                DriveFolderPickerView(parentID: folder.id, parentName: folder.name, onSelect: onSelect)
                            } label: {
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                            }
                            .fixedSize()
                        }
                        }
                    }
                }
            }
            .navigationTitle("Choose Drive Folder")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Use This Folder") {
                        let current = DriveFolder(id: parentID, name: parentName)
                        onSelect(current)
                        dismiss()
                    }
                }
            }
            .task { await loadFolders() }
        }
    }

    @MainActor
    private func loadFolders() async {
        isLoading = true
        do {
            folders = try await drive.listFolders(parentID: parentID)
            isLoading = false
        } catch {
            errorMessage = error.localizedDescription
            isLoading = false
        }
    }
}
