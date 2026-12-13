import SwiftUI

struct SettingsView: View {
    @Environment(AppState.self) private var app
    @Environment(SearchModel.self) private var search

    var body: some View {
        @Bindable var app = app
        @Bindable var search = search
        Form {
            Section("Server") {
                if let api = app.api {
                    LabeledContent("Verbunden mit", value: api.baseURL)
                    Button("Abmelden", role: .destructive) { app.logout() }
                } else {
                    Text("Nicht verbunden").foregroundStyle(.secondary)
                }
            }
            Section("Suche") {
                Picker("Standard-Suchmodus", selection: $search.mode) {
                    ForEach(SearchMode.allCases) { Text($0.label).tag($0) }
                }
                Toggle("Globales Tastenkürzel \(GlobalHotKey.displayString) öffnet die Suche", isOn: $app.hotKeyEnabled)
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .fixedSize()
    }
}
