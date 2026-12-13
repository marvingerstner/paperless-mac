import PDFKit
import SwiftUI

struct DocumentDetailView: View {
    @Environment(AppState.self) private var app
    @Environment(SearchModel.self) private var search
    let document: Document

    enum Preview {
        case loading
        case pdf(PDFDocument)
        case image(NSImage)
        case unsupported
        case failed(String)
    }

    enum Tab: String, CaseIterable, Identifiable {
        case preview = "Vorschau"
        case text = "Text"
        case info = "Details"
        var id: String { rawValue }
    }

    @State private var preview: Preview = .loading
    @State private var tab: Tab = .preview
    @State private var fullDocument: Document?

    private var doc: Document { fullDocument ?? document }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            switch tab {
            case .preview: previewContent
            case .text: textContent
            case .info: infoContent
            }
        }
        .navigationTitle(doc.title)
        .toolbar {
            ToolbarItemGroup {
                Button { app.open(doc) } label: {
                    Label("Öffnen", systemImage: "arrow.up.forward.app")
                }
                .help("Im Standardprogramm öffnen")
                Button { app.saveAs(doc) } label: {
                    Label("Sichern", systemImage: "square.and.arrow.down")
                }
                .help("Sichern unter …")
                Button { app.openInBrowser(doc) } label: {
                    Label("Im Browser", systemImage: "safari")
                }
                .help("In der Paperless-Weboberfläche öffnen")
            }
        }
        .task { await load() }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(doc.title)
                    .font(.title2.weight(.semibold))
                    .textSelection(.enabled)
                    .lineLimit(2)
                Spacer()
                Picker("Ansicht", selection: $tab) {
                    ForEach(Tab.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
            }
            HStack(spacing: 14) {
                if let name = app.correspondentName(doc.correspondent) {
                    Label(name, systemImage: "person")
                }
                if let type = app.documentTypeName(doc.documentType) {
                    Label(type, systemImage: "doc.text")
                }
                if let date = doc.createdDate {
                    Label(date.formatted(date: .long, time: .omitted), systemImage: "calendar")
                }
                if let asn = doc.archiveSerialNumber {
                    Label("ASN \(asn)", systemImage: "number")
                }
            }
            .font(.callout)
            .foregroundStyle(.secondary)
            .lineLimit(1)

            let tags = app.tagList(for: doc)
            if !tags.isEmpty {
                HStack(spacing: 4) {
                    ForEach(tags) { TagChip(tag: $0) }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    // MARK: Tabs

    @ViewBuilder
    private var previewContent: some View {
        switch preview {
        case .loading:
            ProgressView("Vorschau wird geladen …")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .pdf(let pdf):
            PDFKitView(document: pdf, highlightTerms: DocumentQuery.highlightTerms(search.text))
        case .image(let img):
            ScrollView([.horizontal, .vertical]) {
                Image(nsImage: img)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .padding()
            }
        case .unsupported:
            ContentUnavailableView {
                Label("Keine Vorschau verfügbar", systemImage: "eye.slash")
            } description: {
                Text("Dieser Dateityp kann nicht direkt angezeigt werden.")
            } actions: {
                Button("Im Standardprogramm öffnen") { app.open(doc) }
            }
        case .failed(let msg):
            ContentUnavailableView {
                Label("Vorschau fehlgeschlagen", systemImage: "exclamationmark.triangle")
            } description: {
                Text(msg)
            } actions: {
                Button("Erneut versuchen") { Task { await load() } }
            }
        }
    }

    private var textContent: some View {
        ScrollView {
            Text(doc.content?.isEmpty == false ? doc.content! : "Kein erkannter Text vorhanden.")
                .font(.body)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
        }
    }

    private var infoContent: some View {
        Form {
            LabeledContent("Titel", value: doc.title)
            LabeledContent("Korrespondent", value: app.correspondentName(doc.correspondent) ?? "–")
            LabeledContent("Dokumenttyp", value: app.documentTypeName(doc.documentType) ?? "–")
            LabeledContent("Ausgestellt", value: doc.createdDate?.formatted(date: .long, time: .omitted) ?? "–")
            LabeledContent("Hinzugefügt", value: doc.addedDate?.formatted(date: .long, time: .omitted) ?? "–")
            LabeledContent("Archivnummer (ASN)", value: doc.archiveSerialNumber.map(String.init) ?? "–")
            LabeledContent("Seiten", value: doc.pageCount.map(String.init) ?? "–")
            LabeledContent("Originaldatei", value: doc.originalFileName ?? "–")
            LabeledContent("Dateityp", value: doc.mimeType ?? "–")
            LabeledContent("Dokument-ID", value: String(doc.id))
            LabeledContent("Tags", value: app.tagList(for: doc).map(\.name).joined(separator: ", ").ifEmpty("–"))
        }
        .formStyle(.grouped)
        .textSelection(.enabled)
    }

    // MARK: Loading

    private func load() async {
        guard let api = app.api else { return }
        preview = .loading
        async let full = try? api.document(id: document.id)
        do {
            let (data, mime) = try await api.preview(id: document.id)
            if mime == "application/pdf" || data.starts(with: Data("%PDF".utf8)), let pdf = PDFDocument(data: data) {
                preview = .pdf(pdf)
            } else if let img = NSImage(data: data) {
                preview = .image(img)
            } else {
                preview = .unsupported
            }
        } catch is CancellationError {
            return
        } catch {
            preview = .failed(error.localizedDescription)
        }
        if let f = await full { fullDocument = f }
    }
}

private extension String {
    func ifEmpty(_ fallback: String) -> String { isEmpty ? fallback : self }
}

struct PDFKitView: NSViewRepresentable {
    let document: PDFDocument
    let highlightTerms: [String]

    final class Coordinator {
        var lastTerms: [String]?
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displaysPageBreaks = true
        view.backgroundColor = .underPageBackgroundColor
        view.document = document
        applyHighlights(view, context.coordinator)
        return view
    }

    func updateNSView(_ view: PDFView, context: Context) {
        if view.document !== document {
            view.document = document
            context.coordinator.lastTerms = nil
        }
        applyHighlights(view, context.coordinator)
    }

    /// Marks the current search words in the PDF and jumps to the first hit.
    private func applyHighlights(_ view: PDFView, _ coordinator: Coordinator) {
        guard let doc = view.document, coordinator.lastTerms != highlightTerms else { return }
        coordinator.lastTerms = highlightTerms
        var selections: [PDFSelection] = []
        for term in highlightTerms {
            for sel in doc.findString(term, withOptions: [.caseInsensitive, .diacriticInsensitive]).prefix(200) {
                sel.color = NSColor.systemYellow.withAlphaComponent(0.55)
                selections.append(sel)
            }
        }
        view.highlightedSelections = selections.isEmpty ? nil : selections
        if let first = selections.first {
            view.go(to: first)
        }
    }
}
