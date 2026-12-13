import AppKit
import SwiftUI

struct SettingsView: View {
    @Environment(AppState.self) private var app
    @Environment(SearchModel.self) private var search
    @State private var localizer = Localizer.shared
    @State private var lockSheet: LockSettingsSheet.Mode?

    var body: some View {
        if app.lock.isLocked {
            ContentUnavailableView(
                L("Paperless ist gesperrt", "Paperless Is Locked"),
                systemImage: "lock.fill",
                description: Text(L("Entsperre die App im Hauptfenster, um die Einstellungen zu sehen.",
                                    "Unlock the app in the main window to see the settings."))
            )
            .frame(width: 480, height: 260)
        } else {
            form
        }
    }

    private var form: some View {
        @Bindable var app = app
        @Bindable var search = search
        return Form {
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
            Section {
                if let kind = app.lock.kind {
                    LabeledContent(L("Beim Start abfragen", "Ask at startup"), value: kind.label)
                    HStack {
                        Button(L("Ändern …", "Change …")) { lockSheet = .change }
                        Button(L("Ausschalten …", "Turn Off …")) { lockSheet = .remove }
                        Spacer()
                        Button(L("Jetzt sperren", "Lock Now")) { app.lock.lock() }
                    }
                } else {
                    LabeledContent(L("Beim Start abfragen", "Ask at startup"), value: L("Aus", "Off"))
                    Button(L("PIN oder Passwort festlegen …", "Set PIN or Password …")) { lockSheet = .setUp }
                }
            } header: {
                Text(L("App-Sperre", "App Lock"))
            } footer: {
                Text(L("Schützt Paperless vor Blicken, wenn andere deinen Mac benutzen. Mit \(lockShortcut) sperrst du die App jederzeit.",
                       "Keeps Paperless private when others use your Mac. Press \(lockShortcut) to lock the app at any time."))
                    .foregroundStyle(.secondary)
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
        .sheet(item: $lockSheet) { mode in
            LockSettingsSheet(mode: mode)
                .environment(app)
        }
    }

    private var lockShortcut: String { "⌘L" }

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
