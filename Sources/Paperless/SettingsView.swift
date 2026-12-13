import AppKit
import SwiftUI

struct SettingsView: View {
    @Environment(AppState.self) private var app
    @Environment(SearchModel.self) private var search
    @State private var localizer = Localizer.shared

    var body: some View {
        @Bindable var app = app
        @Bindable var search = search
        Form {
            Section(L("Sprache", "Language")) {
                Picker(L("Sprache der Oberfläche", "Interface language"), selection: $localizer.language) {
                    ForEach(AppLanguage.allCases) { Text($0.displayName).tag($0) }
                }
                if localizer.language != localizer.launchLanguage {
                    HStack {
                        Text(L("Menüleiste und Systemdialoge wechseln nach einem Neustart.",
                               "The menu bar and system dialogs switch after a restart."))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button(L("Neu starten", "Restart"), action: relaunch)
                    }
                }
            }
            Section(L("Server", "Server")) {
                if let api = app.api {
                    LabeledContent(L("Verbunden mit", "Connected to"), value: api.baseURL)
                    Button(L("Abmelden", "Sign Out"), role: .destructive) { app.logout() }
                } else {
                    Text(L("Nicht verbunden", "Not connected")).foregroundStyle(.secondary)
                }
            }
            Section(L("Suche", "Search")) {
                Picker(L("Standard-Suchmodus", "Default search mode"), selection: $search.mode) {
                    ForEach(SearchMode.allCases) { Text($0.label).tag($0) }
                }
                Toggle(L("Globales Tastenkürzel \(GlobalHotKey.displayString) öffnet die Suche",
                         "Global shortcut \(GlobalHotKey.displayString) opens the search"),
                       isOn: $app.hotKeyEnabled)
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .fixedSize()
    }

    /// Starts a fresh instance of the app and quits this one.
    private func relaunch() {
        let path = Bundle.main.bundlePath
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/sh")
        task.arguments = ["-c", "sleep 1; /usr/bin/open \"$0\"", path]
        try? task.run()
        NSApp.terminate(nil)
    }
}
