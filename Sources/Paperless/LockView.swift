import SwiftUI

/// Shown instead of the app while the app lock is active.
struct LockView: View {
    @Environment(AppState.self) private var app
    @State private var code = ""
    @State private var error: String?
    @State private var confirmReset = false
    @FocusState private var fieldFocused: Bool

    private var kind: AppLock.Kind { app.lock.kind ?? .password }

    var body: some View {
        VStack(spacing: 22) {
            ZStack(alignment: .bottomTrailing) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 96, height: 96)
                Image(systemName: "lock.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(8)
                    .background(Circle().fill(.secondary))
                    .offset(x: 6, y: 6)
            }
            VStack(spacing: 4) {
                Text(L("Paperless ist gesperrt", "Paperless Is Locked"))
                    .font(.title.weight(.semibold))
                Text(kind == .pin
                     ? L("Gib deine PIN ein, um fortzufahren.", "Enter your PIN to continue.")
                     : L("Gib dein Passwort ein, um fortzufahren.", "Enter your password to continue."))
                    .foregroundStyle(.secondary)
            }

            TimelineView(.periodic(from: .now, by: 1)) { context in
                let remaining = app.lock.lockedOutUntil.map { $0.timeIntervalSince(context.date) } ?? 0
                VStack(spacing: 14) {
                    HStack {
                        SecureField(kind.label, text: $code, prompt: Text(kind.label))
                            .textFieldStyle(.roundedBorder)
                            .controlSize(.large)
                            .frame(width: 260)
                            .focused($fieldFocused)
                            .onSubmit(unlock)
                            .onChange(of: code) {
                                if kind == .pin, code.contains(where: { !$0.isNumber }) {
                                    code = code.filter(\.isNumber)
                                }
                            }
                        Button(L("Entsperren", "Unlock"), action: unlock)
                            .keyboardShortcut(.defaultAction)
                            .controlSize(.large)
                            .disabled(code.isEmpty || remaining > 0)
                    }
                    if remaining > 0 {
                        Label(L("Zu viele Fehlversuche. Nächster Versuch in \(Self.format(remaining)).",
                                "Too many failed attempts. Try again in \(Self.format(remaining))."),
                              systemImage: "hourglass")
                            .foregroundStyle(.orange)
                    } else if let error {
                        Label(error, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                    }
                }
            }

            Button(kind == .pin ? L("PIN vergessen?", "Forgot your PIN?")
                                : L("Passwort vergessen?", "Forgot your password?")) {
                confirmReset = true
            }
            .buttonStyle(.link)
            .font(.callout)
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { fieldFocused = true }
        .confirmationDialog(
            L("App-Sperre zurücksetzen?", "Reset the app lock?"),
            isPresented: $confirmReset
        ) {
            Button(L("Abmelden und Sperre entfernen", "Sign Out and Remove Lock"), role: .destructive) {
                app.resetLockAndSignOut()
            }
        } message: {
            Text(L("Damit niemand die Sperre umgehen kann, wirst du dabei auch vom Server abgemeldet. Melde dich danach neu an; dabei kannst du eine neue Sperre festlegen.",
                   "So the lock cannot be bypassed, this also signs you out of the server. Sign in again afterwards; you can set a new lock at the same time."))
        }
    }

    private func unlock() {
        guard !code.isEmpty else { return }
        switch app.lock.unlock(with: code) {
        case .unlocked:
            error = nil
            app.unlocked()
        case .wrong:
            error = kind == .pin ? L("Falsche PIN.", "Wrong PIN.") : L("Falsches Passwort.", "Wrong password.")
        case .lockedOut:
            error = nil
        }
        code = ""
        fieldFocused = true
    }

    private static func format(_ seconds: TimeInterval) -> String {
        let s = Int(seconds.rounded(.up))
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}

/// Picker for the kind of lock plus the code and its repetition. Used in the sign-in
/// screen and in the settings.
struct LockSetupFields: View {
    @Binding var kind: AppLock.Kind?
    @Binding var code: String
    @Binding var repeated: String
    /// Offer "None" in the picker (sign-in screen) or not (changing an existing lock).
    var allowsNone = true

    var body: some View {
        Picker(L("App-Sperre", "App lock"), selection: $kind) {
            if allowsNone { Text(L("Keine", "None")).tag(AppLock.Kind?.none) }
            ForEach(AppLock.Kind.allCases) { Text($0.label).tag(AppLock.Kind?.some($0)) }
        }
        .onChange(of: kind) { code = ""; repeated = "" }
        if let kind {
            SecureField(kind == .pin ? L("Neue PIN", "New PIN") : L("Neues Passwort", "New password"),
                        text: digitsOnly($code, kind))
            SecureField(L("Wiederholen", "Repeat"), text: digitsOnly($repeated, kind))
        }
    }

    private func digitsOnly(_ text: Binding<String>, _ kind: AppLock.Kind) -> Binding<String> {
        Binding(get: { text.wrappedValue },
                set: { text.wrappedValue = kind == .pin ? $0.filter(\.isNumber) : $0 })
    }

    /// Problem with the current entry, or nil if it can be saved (or no lock is wanted).
    static func problem(kind: AppLock.Kind?, code: String, repeated: String) -> String? {
        guard let kind else { return nil }
        if let message = AppLock.validationMessage(code, kind: kind) { return message }
        if code != repeated {
            return kind == .pin ? L("Die PINs stimmen nicht überein.", "The PINs do not match.")
                                : L("Die Passwörter stimmen nicht überein.", "The passwords do not match.")
        }
        return nil
    }

    /// Footer text: a hint while typing, the problem once both fields are filled in.
    static func footer(kind: AppLock.Kind?, code: String, repeated: String) -> (text: String, isError: Bool) {
        guard let kind else {
            return (L("Optional: Paperless fragt beim Start nach einer PIN oder einem Passwort.",
                      "Optional: Paperless asks for a PIN or password when it starts."), false)
        }
        if !code.isEmpty, !repeated.isEmpty, let problem = problem(kind: kind, code: code, repeated: repeated) {
            return (problem, true)
        }
        switch kind {
        case .pin:
            return (L("\(AppLock.minPINLength) bis \(AppLock.maxPINLength) Ziffern. Wird beim Start der App abgefragt.",
                      "\(AppLock.minPINLength) to \(AppLock.maxPINLength) digits. Asked for when the app starts."), false)
        case .password:
            return (L("Mindestens \(AppLock.minPasswordLength) Zeichen. Wird beim Start der App abgefragt.",
                      "At least \(AppLock.minPasswordLength) characters. Asked for when the app starts."), false)
        }
    }
}

/// Settings sheet to set up, change or remove the app lock.
struct LockSettingsSheet: View {
    enum Mode: Identifiable {
        case setUp, change, remove
        var id: Self { self }
    }

    let mode: Mode
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var current = ""
    @State private var kind: AppLock.Kind?
    @State private var code = ""
    @State private var repeated = ""
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Form {
                Section {
                    if mode != .setUp {
                        SecureField(app.lock.kind == .pin ? L("Aktuelle PIN", "Current PIN")
                                                          : L("Aktuelles Passwort", "Current password"),
                                    text: $current)
                    }
                    if mode != .remove {
                        LockSetupFields(kind: $kind, code: $code, repeated: $repeated, allowsNone: false)
                    }
                } header: {
                    Text(title)
                } footer: {
                    if let error {
                        Text(error).foregroundStyle(.red)
                    } else if mode != .remove {
                        let footer = LockSetupFields.footer(kind: kind, code: code, repeated: repeated)
                        Text(footer.text).foregroundStyle(footer.isError ? .red : .secondary)
                    } else {
                        Text(L("Danach startet Paperless ohne Abfrage.", "Paperless will then start without asking."))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .formStyle(.grouped)
            .onSubmit(save)

            HStack {
                Spacer()
                Button(L("Abbrechen", "Cancel"), role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(confirmLabel, action: save)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canSave)
            }
            .padding([.horizontal, .bottom], 20)
        }
        .frame(width: 420)
        .fixedSize()
        .onAppear { kind = app.lock.kind ?? .pin }
    }

    private var title: String {
        switch mode {
        case .setUp: L("App-Sperre einrichten", "Set Up App Lock")
        case .change: L("App-Sperre ändern", "Change App Lock")
        case .remove: L("App-Sperre ausschalten", "Turn Off App Lock")
        }
    }

    private var confirmLabel: String {
        mode == .remove ? L("Ausschalten", "Turn Off") : L("Sichern", "Save")
    }

    private var canSave: Bool {
        if mode != .setUp, current.isEmpty { return false }
        if mode != .remove, LockSetupFields.problem(kind: kind, code: code, repeated: repeated) != nil { return false }
        return true
    }

    private func save() {
        guard canSave else { return }
        if mode != .setUp, !app.lock.matches(current) {
            error = app.lock.kind == .pin ? L("Die aktuelle PIN ist falsch.", "The current PIN is wrong.")
                                          : L("Das aktuelle Passwort ist falsch.", "The current password is wrong.")
            current = ""
            return
        }
        if mode == .remove {
            app.lock.disable()
        } else if let kind {
            app.lock.enable(kind: kind, code: code)
        }
        dismiss()
    }
}
