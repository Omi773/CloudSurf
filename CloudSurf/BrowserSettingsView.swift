import SwiftUI

struct BrowserSettingsView: View {
    @EnvironmentObject private var browser: BrowserStore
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
                    permissionPicker("Microphone", selection: $browser.microphonePermission)
                    permissionPicker("Camera", selection: $browser.cameraPermission)
                    permissionPicker("Location", selection: $browser.locationPermission)
                }
                Section("Downloads") {
                    Picker("Save downloads to", selection: $browser.downloadDestination) {
                        Text("Google Drive").tag("Google Drive")
                        Text("On My iPhone").tag("On My iPhone")
                    }
                    if browser.downloadDestination == "Google Drive" {
                        HStack {
                            Text("Drive folder")
                            Spacer()
                            Text(browser.selectedDriveFolderName).foregroundStyle(.secondary)
                        }
                        Button("Choose Google Drive folder") { }
                    }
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
        }
    }

    private func permissionPicker(_ title: String, selection: Binding<SitePermission>) -> some View {
        Picker(title, selection: selection) {
            ForEach(SitePermission.allCases) { Text($0.rawValue.capitalized).tag($0) }
        }
    }
}
