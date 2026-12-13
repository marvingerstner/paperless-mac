import SwiftUI

struct LoginView: View {
    @Environment(AppState.self) private var app

    enum Method: String, CaseIterable, Identifiable {
        case password = "Benutzername & Passwort"
        case token = "API-Token"
        var id: String { rawValue }
    }

    @State private var server = ""
    @State private var method: Method = .password
    @State private var username = ""
    @State private var password = ""
    @State private var token = ""
    @State private var isWorking = false
    @State private var error: String?

    var body: some View {
        VStack(spacing: 22) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 96, height: 96)
            VStack(spacing: 4) {
                Text("Mit Paperless verbinden")
                    .font(.title.weight(.semibold))
                Text("Gib die Adresse deines Paperless-ngx-Servers ein.")
                    .foregroundStyle(.secondary)
            }

            Form {
                TextField("Server", text: $server, prompt: Text("https://paperless.example.com"))
                    .textContentType(.URL)
                Picker("Anmeldung", selection: $method) {
                    ForEach(Method.allCases) { Text($0.rawValue).tag($0) }
                }
                if method == .password {
                    TextField("Benutzername", text: $username)
                        .textContentType(.username)
                    SecureField("Passwort", text: $password)
                        .textContentType(.password)
                } else {
                    SecureField("API-Token", text: $token)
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
                Button("Verbinden", action: connect)
                    .keyboardShortcut(.defaultAction)
                    .controlSize(.large)
                    .disabled(isWorking || !canConnect)
            }

            Text("Das API-Token wird sicher im macOS-Schlüsselbund gespeichert.")
                .font(.footnote)
                .foregroundStyle(.tertiary)
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { if server.isEmpty { server = app.serverURL } }
    }

    private var canConnect: Bool {
        guard !server.trimmingCharacters(in: .whitespaces).isEmpty else { return false }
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
                app.login(server: base, token: t)
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}
