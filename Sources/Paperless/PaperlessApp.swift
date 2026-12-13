import SwiftUI

/// Files dropped on the Dock icon or opened via "Open With → Paperless" are offered for upload.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func application(_ application: NSApplication, open urls: [URL]) {
        MainActor.assumeIsolated {
            AppState.shared.bringToFront()
            AppState.shared.queueUploads(urls)
        }
    }
}

@main
struct PaperlessApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var app = AppState.shared
    @State private var localizer = Localizer.shared

    var body: some Scene {
        Window("Paperless", id: "main") {
            RootView()
                .environment(app)
                .environment(app.search)
                .environment(\.locale, localizer.language.locale)
        }
        .defaultSize(width: 1280, height: 820)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button(L("Dokumente hinzufügen …", "Add Documents …")) { app.showImporter = true }
                    .keyboardShortcut("o")
                    .disabled(app.api == nil || app.lock.isLocked)
            }
            CommandGroup(after: .textEditing) {
                Button(L("Suchen", "Search")) { app.searchFocusRequest += 1 }
                    .keyboardShortcut("f")
            }
            CommandGroup(after: .toolbar) {
                Button(L("Aktualisieren", "Reload")) { Task { await app.reloadAll() } }
                    .keyboardShortcut("r")
                    .disabled(app.api == nil || app.lock.isLocked)
            }
            CommandGroup(before: .systemServices) {
                Button(L("Paperless sperren", "Lock Paperless")) { app.lock.lock() }
                    .keyboardShortcut("l")
                    .disabled(!app.lock.isEnabled || app.lock.isLocked)
            }
        }

        Settings {
            SettingsView()
                .environment(app)
                .environment(app.search)
                .environment(\.locale, localizer.language.locale)
        }
    }
}

struct RootView: View {
    @Environment(AppState.self) private var app
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        @Bindable var app = app
        Group {
            if app.lock.isLocked {
                LockView()
            } else if app.api == nil {
                LoginView()
            } else {
                ContentView()
            }
        }
        .onAppear { app.openMainWindow = { openWindow(id: "main") } }
        .alert(L("Fehler", "Error"), isPresented: Binding(
            get: { app.errorMessage != nil },
            set: { if !$0 { app.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(app.errorMessage ?? "")
        }
    }
}
