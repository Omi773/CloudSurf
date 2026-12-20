import SwiftUI

struct BrowserSettingsView: View {
    @EnvironmentObject private var browser: BrowserStore
    @StateObject private var drive = GoogleDriveService.shared
    @StateObject private var adGuard = AdGuardFilterService.shared
    @State private var adGuardURLText = AdGuardFilterService.shared.subscriptionURL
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
                    Text("Uses built-in rules plus the supported AdGuard host-rule subset configured below. Advanced AdGuard rules are not supported.")
                        .font(.caption).foregroundStyle(.secondary)
                    permissionPicker("Microphone", selection: $browser.microphonePermission)
                    permissionPicker("Camera", selection: $browser.cameraPermission)
                    permissionPicker("Location preference (not enforced)", selection: $browser.locationPermission)
                    Text("Camera and microphone settings above are default choices. Site-specific overrides are available below. Location is an informational preference on this iOS deployment; WebKit does not expose the required public per-origin geolocation delegate here.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section("AdGuard filter subscriptions") {
                    TextField("HTTPS filter-list URL", text: $adGuardURLText)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                    Button("Add / Update Filter List") {
                        Task { await adGuard.updateSubscription(adGuardURLText) }
                    }
                    .disabled(adGuardURLText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    if !adGuard.subscriptionURL.isEmpty {
                        Button("Refresh Filter List") {
                            Task { await adGuard.refresh() }
                        }
                        Button("Remove Custom Filter List", role: .destructive) {
                            adGuardURLText = ""
                            Task { await adGuard.updateSubscription("") }
                        }
                    }
                    Text(adGuard.status).font(.caption).foregroundStyle(.secondary)
                    Text("Imports the basic AdGuard host-blocking rule subset supported by WebKit. Cosmetic rules, exception rules, scriptlets and the complete AdGuard syntax are not supported.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if let host = browser.currentURL?.host {
                    Section("Permissions for \(host)") {
                        permissionPicker("Microphone", selection: Binding(
                            get: { browser.permission(for: host, kind: "microphone", fallback: browser.microphonePermission) },
                            set: { browser.setPermission($0, for: host, kind: "microphone") }
                        ))
                        permissionPicker("Camera", selection: Binding(
                            get: { browser.permission(for: host, kind: "camera", fallback: browser.cameraPermission) },
                            set: { browser.setPermission($0, for: host, kind: "camera") }
                        ))
                        Text("These overrides apply to this hostname and are enforced when the website requests camera or microphone access.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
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
                Section("Extensions") {
                    NavigationLink {
                        BrowserExtensionsView().environmentObject(browser)
                    } label: {
                        Label("User Scripts", systemImage: "puzzlepiece")
                    }
                    Text("CloudSurf supports domain-scoped JavaScript user scripts. Safari Web Extension packages are not installable inside WKWebView.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section("CloudSurf") {
                    LabeledContent("Version", value: "0.1.0")
                    LabeledContent("Browser engine", value: "Apple WebKit")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .task {
                if !adGuard.subscriptionURL.isEmpty && adGuard.ruleList == nil {
                    await adGuard.refresh()
                }
            }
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
