import SwiftUI

struct UploadView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Bindable var session: UploadSession

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(session.items.count == 1 ? L("Dokument hinzufügen", "Add Document") : L("\(session.items.count) Dokumente hinzufügen", "Add \(session.items.count) Documents"))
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
                    TextField(L("Titel", "Title"), text: $session.title, prompt: Text(L("Automatisch aus dem Dateinamen", "Automatic, from the file name")))
                }
                Picker(L("Korrespondent", "Correspondent"), selection: $session.correspondent) {
                    Text(L("Automatisch", "Automatic")).tag(Int?.none)
                    Divider()
                    ForEach(app.correspondents) { Text($0.name).tag(Int?.some($0.id)) }
                }
                Picker(L("Dokumenttyp", "Document type"), selection: $session.documentType) {
                    Text(L("Automatisch", "Automatic")).tag(Int?.none)
                    Divider()
                    ForEach(app.documentTypes) { Text($0.name).tag(Int?.some($0.id)) }
                }
                LabeledContent(L("Tags", "Tags")) {
                    TagPicker(selection: $session.tags)
                }
            }
            .formStyle(.grouped)
            .disabled(session.isRunning || session.isFinished)
            .scrollDisabled(true)
            .fixedSize(horizontal: false, vertical: true)

            HStack {
                if session.isFinished {
                    Text(L("\(session.succeededCount) von \(session.items.count) erfolgreich hinzugefügt", "\(session.succeededCount) of \(session.items.count) added successfully"))
                        .foregroundStyle(.secondary)
                } else {
                    Text(L("Paperless erkennt Felder automatisch, wenn du nichts auswählst.", "Paperless fills in any field you leave on automatic."))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if session.isFinished {
                    Button(L("Fertig", "Done")) { dismiss() }
                        .keyboardShortcut(.defaultAction)
                } else {
                    Button(session.isRunning ? L("Schließen", "Close") : L("Abbrechen", "Cancel")) { dismiss() }
                        .keyboardShortcut(.cancelAction)
                        .help(session.isRunning ? L("Upload läuft im Hintergrund weiter", "The upload continues in the background") : "")
                    Button(L("Hochladen", "Upload")) {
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
                    Button(L("Anzeigen", "Show")) {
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
        return names.isEmpty ? L("Automatisch", "Automatic") : names.joined(separator: ", ")
    }
}
