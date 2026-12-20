import SwiftUI

struct BrowserExtensionsView: View {
    @EnvironmentObject private var browser: BrowserStore
    @State private var showingEditor = false

    var body: some View {
        List {
            Section {
                ForEach(browser.userScripts) { script in
                    Toggle(isOn: Binding(
                        get: { script.isEnabled },
                        set: { browser.setUserScriptEnabled(script.id, enabled: $0) }
                    )) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(script.name).font(.body.weight(.medium))
                            Text(script.domains).font(.caption).foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                    }
                }
                .onDelete { offsets in
                    let ids = offsets.map { browser.userScripts[$0].id }
                    ids.forEach(browser.removeUserScript)
                }
            } header: {
                Text("Installed user scripts")
            } footer: {
                Text("Scripts run at the end of page loading on the domains you specify. They can read and modify those pages. Only install scripts you trust.")
            }

            Section {
                Text("CloudSurf user scripts are a lightweight in-app extension system. They are not Safari Web Extensions and cannot install Safari extension packages.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Extensions")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showingEditor = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Add user script")
            }
        }
        .sheet(isPresented: $showingEditor) {
            UserScriptEditorView { name, domains, source in
                browser.addUserScript(name: name, domains: domains, source: source)
            }
        }
    }
}

private struct UserScriptEditorView: View {
    @Environment(\.dismiss) private var dismiss
    let onSave: (String, String, String) -> Void

    @State private var name = ""
    @State private var domains = ""
    @State private var source = ""

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !domains.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Script details") {
                    TextField("Name", text: $name)
                    TextField("example.com, *.example.org", text: $domains)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Text("Enter comma-separated hostnames. A script only runs on matching sites.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Section("JavaScript") {
                    TextEditor(text: $source)
                        .font(.system(.footnote, design: .monospaced))
                        .frame(minHeight: 220)
                }
                Section {
                    Text("Scripts execute with access to the matching page. Review the source before installing.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("New User Script")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        onSave(name, domains, source)
                        dismiss()
                    }
                    .disabled(!canSave)
                }
            }
        }
    }
}
