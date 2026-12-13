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
        case preview
        case text
        case info
        var id: String { rawValue }
        var label: String {
            switch self {
            case .preview: L("Vorschau", "Preview")
            case .text: L("Text", "Text")
            case .info: L("Details", "Details")
            }
        }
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
                    Label(L("Öffnen", "Open"), systemImage: "arrow.up.forward.app")
                }
                .help(L("Im Standardprogramm öffnen", "Open in default app"))
                Button { app.saveAs(doc) } label: {
                    Label(L("Sichern", "Save"), systemImage: "square.and.arrow.down")
                }
                .help(L("Sichern unter …", "Save as …"))
                Button { app.openInBrowser(doc) } label: {
                    Label(L("Im Browser", "In Browser"), systemImage: "safari")
                }
                .help(L("In der Paperless-Weboberfläche öffnen", "Open in the Paperless web interface"))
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
                Picker(L("Ansicht", "View"), selection: $tab) {
                    ForEach(Tab.allCases) { Text($0.label).tag($0) }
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
                    Label(longDate(date), systemImage: "calendar")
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
            ProgressView(L("Vorschau wird geladen …", "Loading preview …"))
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
                Label(L("Keine Vorschau verfügbar", "No Preview Available"), systemImage: "eye.slash")
            } description: {
                Text(L("Dieser Dateityp kann nicht direkt angezeigt werden.", "This file type cannot be shown here."))
            } actions: {
                Button(L("Im Standardprogramm öffnen", "Open in Default App")) { app.open(doc) }
            }
        case .failed(let msg):
            ContentUnavailableView {
                Label(L("Vorschau fehlgeschlagen", "Preview Failed"), systemImage: "exclamationmark.triangle")
            } description: {
                Text(msg)
            } actions: {
                Button(L("Erneut versuchen", "Try Again")) { Task { await load() } }
            }
        }
    }

    private var textContent: some View {
        ScrollView {
            Text(doc.content?.isEmpty == false ? doc.content! : L("Kein erkannter Text vorhanden.", "No recognized text available."))
                .font(.body)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
        }
    }

    private var infoContent: some View {
        Form {
            LabeledContent(L("Titel", "Title"), value: doc.title)
            LabeledContent(L("Korrespondent", "Correspondent"), value: app.correspondentName(doc.correspondent) ?? "–")
            LabeledContent(L("Dokumenttyp", "Document type"), value: app.documentTypeName(doc.documentType) ?? "–")
            LabeledContent(L("Ausgestellt", "Created"), value: doc.createdDate.map(longDate) ?? "–")
            LabeledContent(L("Hinzugefügt", "Added"), value: doc.addedDate.map(longDate) ?? "–")
            LabeledContent(L("Archivnummer (ASN)", "Archive serial number (ASN)"), value: doc.archiveSerialNumber.map(String.init) ?? "–")
            LabeledContent(L("Seiten", "Pages"), value: doc.pageCount.map(String.init) ?? "–")
            LabeledContent(L("Originaldatei", "Original file"), value: doc.originalFileName ?? "–")
            LabeledContent(L("Dateityp", "File type"), value: doc.mimeType ?? "–")
            LabeledContent(L("Dokument-ID", "Document ID"), value: String(doc.id))
            LabeledContent(L("Tags", "Tags"), value: app.tagList(for: doc).map(\.name).joined(separator: ", ").ifEmpty("–"))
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

private func longDate(_ date: Date) -> String {
    date.formatted(Date.FormatStyle(date: .long, time: .omitted, locale: Localizer.shared.language.locale))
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
