import SwiftUI

struct LoginView: View {
    @Environment(AppState.self) private var app

    enum Method: String, CaseIterable, Identifiable {
        case password
        case token
        var id: String { rawValue }
        var label: String {
            switch self {
            case .password: L("Benutzername & Passwort", "Username & password")
            case .token: L("API-Token", "API token")
            }
        }
    }

    @State private var server = ""
    @State private var method: Method = .password
    @State private var username = ""
    @State private var password = ""
    @State private var token = ""
    @State private var isWorking = false
    @State private var error: String?
    @State private var lockKind: AppLock.Kind?
    @State private var lockCode = ""
    @State private var lockRepeated = ""

    @State private var localizer = Localizer.shared

    var body: some View {
        VStack(spacing: 22) {
            Picker(L("Sprache", "Language"), selection: $localizer.language) {
                ForEach(AppLanguage.allCases) { Text($0.displayName).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            .help(L("Sprache der Oberfläche – später auch in den Einstellungen änderbar",
                    "Interface language, can be changed later in the settings"))

            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 96, height: 96)
            VStack(spacing: 4) {
                Text(L("Mit Paperless verbinden", "Connect to Paperless"))
                    .font(.title.weight(.semibold))
                Text(L("Gib die Adresse deines Paperless-ngx-Servers ein.", "Enter the address of your Paperless-ngx server."))
                    .foregroundStyle(.secondary)
            }

            Form {
                Section {
                    TextField("Server", text: $server, prompt: Text("https://paperless.example.com"))
                        .textContentType(.URL)
                    Picker(L("Anmeldung", "Sign in with"), selection: $method) {
                        ForEach(Method.allCases) { Text($0.label).tag($0) }
                    }
                    if method == .password {
                        TextField(L("Benutzername", "Username"), text: $username)
                            .textContentType(.username)
                        SecureField(L("Passwort", "Password"), text: $password)
                            .textContentType(.password)
                    } else {
                        SecureField(L("API-Token", "API token"), text: $token)
                    }
                }
                if !app.lock.isEnabled {
                    Section {
                        LockSetupFields(kind: $lockKind, code: $lockCode, repeated: $lockRepeated)
                    } footer: {
                        let footer = LockSetupFields.footer(kind: lockKind, code: lockCode, repeated: lockRepeated)
                        Text(footer.text)
                            .foregroundStyle(footer.isError ? .red : .secondary)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .formStyle(.grouped)
            .frame(width: 460)
            .scrollDisabled(true)
            .fixedSize(horizontal: false, vertical: true)
            .onSubmit(connect)

            if let error {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
                    .frame(width: 440)
            }

            HStack {
                if isWorking { ProgressView().controlSize(.small) }
                Button(L("Verbinden", "Connect"), action: connect)
                    .keyboardShortcut(.defaultAction)
                    .controlSize(.large)
                    .disabled(isWorking || !canConnect)
            }

            Text(L("Das API-Token wird sicher im macOS-Schlüsselbund gespeichert.", "The API token is stored securely in the macOS keychain."))
                .font(.footnote)
                .foregroundStyle(.tertiary)
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { if server.isEmpty { server = app.serverURL } }
    }

    private var canConnect: Bool {
        guard !server.trimmingCharacters(in: .whitespaces).isEmpty else { return false }
        if !app.lock.isEnabled, LockSetupFields.problem(kind: lockKind, code: lockCode, repeated: lockRepeated) != nil {
            return false
        }
        return method == .password ? !username.isEmpty && !password.isEmpty : !token.isEmpty
    }

    private func connect() {
        guard canConnect, !isWorking else { return }
        guard let base = PaperlessAPI.normalize(server) else {
            error = APIError.invalidURL.localizedDescription
            return
        }
        isWorking = true
        error = nil
        Task {
            defer { isWorking = false }
            do {
                let t = method == .password
                    ? try await PaperlessAPI.fetchToken(baseURL: base, username: username, password: password)
                    : token.trimmingCharacters(in: .whitespacesAndNewlines)
                try await PaperlessAPI(baseURL: base, token: t).verify()
                password = ""
                if !app.lock.isEnabled, let lockKind {
                    app.lock.enable(kind: lockKind, code: lockCode)
                }
                lockCode = ""; lockRepeated = ""
                app.login(server: base, token: t)
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}
