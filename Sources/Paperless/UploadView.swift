import SwiftUI

struct UploadView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Bindable var session: UploadSession

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(session.items.count == 1 ? "Dokument hinzufügen" : "\(session.items.count) Dokumente hinzufügen")
                .font(.title2.weight(.semibold))
                .padding([.horizontal, .top], 20)
                .padding(.bottom, 12)

            List {
                ForEach(session.items) { item in
                    HStack(spacing: 10) {
                        Image(nsImage: NSWorkspace.shared.icon(forFile: item.url.path))
                            .resizable()
                            .frame(width: 28, height: 28)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.url.lastPathComponent).lineLimit(1).truncationMode(.middle)
                            statusText(item.status)
                        }
                        Spacer()
                        statusIcon(item.status)
                        if !session.isRunning && !session.isFinished {
                            Button {
                                session.remove(item)
                                if session.items.isEmpty { dismiss() }
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                            }
                            .buttonStyle(.borderless)
                            .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
            .listStyle(.bordered)
            .frame(minHeight: 70, maxHeight: 200)
            .padding(.horizontal, 20)

            Form {
                if session.items.count == 1 {
                    TextField("Titel", text: $session.title, prompt: Text("Automatisch aus dem Dateinamen"))
                }
                Picker("Korrespondent", selection: $session.correspondent) {
                    Text("Automatisch").tag(Int?.none)
                    Divider()
                    ForEach(app.correspondents) { Text($0.name).tag(Int?.some($0.id)) }
                }
                Picker("Dokumenttyp", selection: $session.documentType) {
                    Text("Automatisch").tag(Int?.none)
                    Divider()
                    ForEach(app.documentTypes) { Text($0.name).tag(Int?.some($0.id)) }
                }
                LabeledContent("Tags") {
                    TagPicker(selection: $session.tags)
                }
            }
            .formStyle(.grouped)
            .disabled(session.isRunning || session.isFinished)
            .scrollDisabled(true)
            .fixedSize(horizontal: false, vertical: true)

            HStack {
                if session.isFinished {
                    Text("\(session.succeededCount) von \(session.items.count) erfolgreich hinzugefügt")
                        .foregroundStyle(.secondary)
                } else {
                    Text("Paperless erkennt Felder automatisch, wenn du nichts auswählst.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if session.isFinished {
                    Button("Fertig") { dismiss() }
                        .keyboardShortcut(.defaultAction)
                } else {
                    Button(session.isRunning ? "Schließen" : "Abbrechen") { dismiss() }
                        .keyboardShortcut(.cancelAction)
                        .help(session.isRunning ? "Upload läuft im Hintergrund weiter" : "")
                    Button("Hochladen") {
                        guard let api = app.api else { return }
                        session.start(api: api) { app.search.refresh() }
                    }
                    .keyboardShortcut(.defaultAction)
                    .disabled(session.isRunning || session.items.isEmpty)
                }
            }
            .padding(20)
        }
        .frame(width: 540)
    }

    @ViewBuilder
    private func statusText(_ status: UploadSession.Status) -> some View {
        let color: Color = if case .failed = status { .red } else { .secondary }
        Text(status.label)
            .font(.caption)
            .foregroundStyle(color)
            .lineLimit(2)
    }

    @ViewBuilder
    private func statusIcon(_ status: UploadSession.Status) -> some View {
        switch status {
        case .waiting:
            EmptyView()
        case .uploading, .processing:
            ProgressView().controlSize(.small)
        case .done(let id):
            HStack(spacing: 6) {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                if let id {
                    Button("Anzeigen") {
                        Task {
                            if let doc = try? await app.api?.document(id: id) {
                                app.search.selectedDocument = doc
                                dismiss()
                            }
                        }
                    }
                    .buttonStyle(.link)
                }
            }
        case .failed:
            Image(systemName: "xmark.octagon.fill").foregroundStyle(.red)
        }
    }
}

struct TagPicker: View {
    @Environment(AppState.self) private var app
    @Binding var selection: Set<Int>

    var body: some View {
        Menu {
            ForEach(app.tags) { tag in
                Toggle(tag.name, isOn: Binding(
                    get: { selection.contains(tag.id) },
                    set: { on in if on { selection.insert(tag.id) } else { selection.remove(tag.id) } }
                ))
            }
        } label: {
            Text(label).lineLimit(1)
        }
        .fixedSize()
    }

    private var label: String {
        let names = app.tags.filter { selection.contains($0.id) }.map(\.name)
        return names.isEmpty ? "Automatisch" : names.joined(separator: ", ")
    }
}
