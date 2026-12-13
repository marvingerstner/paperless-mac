import SwiftUI

struct DocumentListView: View {
    @Environment(AppState.self) private var app
    @Environment(SearchModel.self) private var search
    var listFocused: FocusState<Bool>.Binding
    var onExit: () -> Void

    var body: some View {
        @Bindable var search = search
        List(selection: $search.selection) {
            ForEach(search.documents) { doc in
                DocumentRow(document: doc)
                    .tag(doc.id)
                    .onAppear { search.loadMoreIfNeeded(after: doc) }
            }
            if search.isLoading && !search.documents.isEmpty {
                HStack {
                    Spacer()
                    ProgressView().controlSize(.small)
                    Spacer()
                }
                .listRowSeparator(.hidden)
            }
        }
        .listStyle(.inset)
        .focused(listFocused)
        .onExitCommand(perform: onExit)
        .contextMenu(forSelectionType: Int.self) { ids in
            if let doc = document(ids) {
                Button(L("Öffnen", "Open")) { app.open(doc) }
                Button(L("Original öffnen", "Open Original")) { app.open(doc, original: true) }
                Divider()
                Button(L("Sichern unter …", "Save As …")) { app.saveAs(doc) }
                Button(L("Im Browser öffnen", "Open in Browser")) { app.openInBrowser(doc) }
                Button(L("Link kopieren", "Copy Link")) { app.copyLink(doc) }
            }
        } primaryAction: { ids in
            if let doc = document(ids) { app.open(doc) }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            header
        }
        .overlay { emptyState }
    }

    private func document(_ ids: Set<Int>) -> Document? {
        guard let id = ids.first else { return nil }
        return search.documents.first { $0.id == id }
    }

    private var header: some View {
        @Bindable var search = search
        return VStack(spacing: 0) {
            HStack(spacing: 8) {
                Picker(L("Suchmodus", "Search mode"), selection: $search.mode) {
                    ForEach(SearchMode.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                .help(L("Volltext nutzt den Paperless-Suchindex (Wörter, Phrasen, tag:…). „Titel & Inhalt“ sucht nach Teilwörtern.",
                         "Full text uses the Paperless search index (words, phrases, tag:…). “Title & content” matches parts of words."))

                Spacer()

                if search.isLoading {
                    ProgressView().controlSize(.small)
                }
                Text(countLabel)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()

                Menu {
                    Picker(L("Sortierung", "Sort order"), selection: $search.sort) {
                        ForEach(SortOrder.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.inline)
                } label: {
                    Image(systemName: "arrow.up.arrow.down")
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .help(L("Sortierung", "Sort order"))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            Divider()
        }
        .background(.bar)
    }

    private var countLabel: String {
        guard search.hasLoaded else { return "" }
        let n = search.totalCount.formatted(.number.locale(Localizer.shared.language.locale))
        return search.totalCount == 1 ? L("1 Dokument", "1 document") : L("\(n) Dokumente", "\(n) documents")
    }

    @ViewBuilder
    private var emptyState: some View {
        if let error = search.error, search.documents.isEmpty {
            ContentUnavailableView {
                Label(L("Suche fehlgeschlagen", "Search failed"), systemImage: "exclamationmark.triangle")
            } description: {
                Text(error)
            } actions: {
                Button(L("Erneut versuchen", "Try Again")) { search.refresh() }
            }
        } else if search.documents.isEmpty && search.hasLoaded && !search.isLoading {
            if search.query.trimmedText.isEmpty {
                ContentUnavailableView(L("Keine Dokumente", "No Documents"), systemImage: "doc",
                                       description: Text(L("In dieser Ansicht gibt es noch keine Dokumente.", "There are no documents in this view yet.")))
            } else {
                ContentUnavailableView(L("Keine Ergebnisse für „\(search.query.trimmedText)“", "No Results for “\(search.query.trimmedText)”"),
                                       systemImage: "magnifyingglass",
                                       description: Text(L("Überprüfe die Schreibweise oder starte eine neue Suche.", "Check the spelling or try a new search.")))
            }
        } else if !search.hasLoaded {
            ProgressView()
        }
    }
}

struct DocumentRow: View {
    @Environment(AppState.self) private var app
    let document: Document

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ThumbnailView(documentID: document.id)
                .frame(width: 46, height: 60)

            VStack(alignment: .leading, spacing: 3) {
                Text(document.title)
                    .font(.headline)
                    .lineLimit(2)

                HStack(spacing: 6) {
                    if let name = app.correspondentName(document.correspondent) {
                        Text(name).lineLimit(1)
                    }
                    if let date = document.createdDate {
                        if document.correspondent != nil { Text("·") }
                        Text(date, format: .dateTime.day().month(.twoDigits).year())
                    }
                    if let type = app.documentTypeName(document.documentType) {
                        Text("·")
                        Text(type).lineLimit(1)
                    }
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)

                if let html = document.searchHit?.highlights, !html.isEmpty {
                    Text(Highlight.attributed(html))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                let tags = app.tagList(for: document)
                if !tags.isEmpty {
                    HStack(spacing: 4) {
                        ForEach(tags.prefix(4)) { TagChip(tag: $0) }
                        if tags.count > 4 {
                            Text("+\(tags.count - 4)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.top, 1)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }
}

struct TagChip: View {
    let tag: Tag

    var body: some View {
        Text(tag.name)
            .font(.caption2.weight(.medium))
            .lineLimit(1)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(tag.swiftColor, in: Capsule())
            .foregroundStyle(tag.swiftTextColor)
    }
}

struct ThumbnailView: View {
    @Environment(AppState.self) private var app
    let documentID: Int
    @State private var image: NSImage?

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 4)
                .fill(.quaternary.opacity(0.5))
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                Image(systemName: "doc.text")
                    .foregroundStyle(.tertiary)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(.separator, lineWidth: 0.5))
        .task(id: documentID) {
            guard let api = app.api else { return }
            image = await ThumbnailCache.shared.image(for: documentID, api: api)
        }
    }
}
