import SwiftUI

struct BrowserSettingsView: View {
    @EnvironmentObject private var browser: BrowserStore
    @StateObject private var drive = GoogleDriveService.shared
    @State private var driveError: String?
    @State private var showingFolderPicker = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Appearance") {
                    Picker("Browser theme", selection: $browser.appearance) {
                        ForEach(BrowserAppearance.allCases) { Text($0.rawValue.capitalized).tag($0) }
                    }
                    Toggle("Force dark websites", isOn: $browser.forceWebsiteDarkMode)
                    Slider(value: $browser.pageZoom, in: 50...200, step: 5)
                    Text("Page zoom: \(Int(browser.pageZoom))%").font(.caption).foregroundStyle(.secondary)
                    Toggle("Request desktop websites", isOn: $browser.desktopMode)
                }
                Section("Privacy & protection") {
                    Toggle("Ad and tracker blocking", isOn: $browser.adBlockingEnabled)
                    Text("Uses a built-in starter ruleset for common ad and tracker domains; full AdGuard filter subscriptions are not supported yet.")
                        .font(.caption).foregroundStyle(.secondary)
                    permissionPicker("Microphone", selection: $browser.microphonePermission)
                    permissionPicker("Camera", selection: $browser.cameraPermission)
                    permissionPicker("Location", selection: $browser.locationPermission)
                    Text("Location access is still governed by iOS and WebKit. This preference is saved but is not yet a per-site location enforcement layer.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section("Google Drive") {
                    HStack {
                        Label(drive.isSignedIn ? "Google Drive connected" : "Google Drive not connected",
                              systemImage: drive.isSignedIn ? "checkmark.icloud.fill" : "icloud")
                        Spacer()
                        if drive.isSignedIn {
                            Button("Disconnect", role: .destructive) { drive.signOut() }
                                .font(.caption)
                        }
                    }
                    if !drive.isSignedIn {
                        Button("Connect Google Drive") {
                            Task {
                                do { try await drive.signIn() }
                                catch { driveError = error.localizedDescription }
                            }
                        }
                    } else {
                        Button {
                            showingFolderPicker = true
                        } label: {
                            HStack {
                                Text("Download folder")
                                Spacer()
                                Text(browser.selectedDriveFolderName).foregroundStyle(.secondary)
                            }
                        }
                    }
                    Text("Drive access uses Google OAuth. Full folder browsing requires approval for the Drive scope in your Google Cloud project.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section("Downloads") {
                    Picker("Save downloads to", selection: $browser.downloadDestination) {
                        Text("Google Drive").tag("Google Drive")
                        Text("On My iPhone").tag("On My iPhone")
                    }
                    if browser.downloadDestination == "On My iPhone" {
                        Text("Local downloads will be saved in CloudSurf's Documents folder, visible in Files.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                Section("Compatibility") {
                    Text("Safari app extensions cannot be installed directly inside WKWebView. CloudSurf will need its own compatible in-app extension system.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section("CloudSurf") {
                    LabeledContent("Version", value: "0.1.0")
                    LabeledContent("Browser engine", value: "Apple WebKit")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { browser.showSettings = false }
                }
            }
            .sheet(isPresented: $showingFolderPicker) {
                DriveFolderPickerView(parentID: "root", parentName: "My Drive") { folder in
                    browser.selectedDriveFolderID = folder.id
                    browser.selectedDriveFolderName = folder.name
                    showingFolderPicker = false
                }
            }
            .alert("Google Drive", isPresented: Binding(
                get: { driveError != nil },
                set: { if !$0 { driveError = nil } }
            )) {
                Button("OK", role: .cancel) { driveError = nil }
            } message: {
                Text(driveError ?? "")
            }
        }
    }

    private func permissionPicker(_ title: String, selection: Binding<SitePermission>) -> some View {
        Picker(title, selection: selection) {
            ForEach(SitePermission.allCases) { Text($0.rawValue.capitalized).tag($0) }
        }
    }
}
