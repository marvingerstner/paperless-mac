import SwiftUI

/// Files dropped on the Dock icon or opened via "Öffnen mit → Paperless" are offered for upload.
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

    var body: some Scene {
        Window("Paperless", id: "main") {
            RootView()
                .environment(app)
                .environment(app.search)
        }
        .defaultSize(width: 1280, height: 820)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Dokumente hinzufügen …") { app.showImporter = true }
                    .keyboardShortcut("o")
                    .disabled(app.api == nil)
            }
            CommandGroup(after: .textEditing) {
                Button("Suchen") { app.searchFocusRequest += 1 }
                    .keyboardShortcut("f")
            }
            CommandGroup(after: .toolbar) {
                Button("Aktualisieren") { Task { await app.reloadAll() } }
                    .keyboardShortcut("r")
                    .disabled(app.api == nil)
            }
        }

        Settings {
            SettingsView()
                .environment(app)
                .environment(app.search)
        }
    }
}

struct RootView: View {
    @Environment(AppState.self) private var app
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        @Bindable var app = app
        Group {
            if app.api == nil {
                LoginView()
            } else {
                ContentView()
            }
        }
        .onAppear { app.openMainWindow = { openWindow(id: "main") } }
        .alert("Fehler", isPresented: Binding(
            get: { app.errorMessage != nil },
            set: { if !$0 { app.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(app.errorMessage ?? "")
        }
    }
}
