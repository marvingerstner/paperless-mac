import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @Environment(AppState.self) private var app
    @Environment(SearchModel.self) private var search
    @FocusState private var searchFocused: Bool
    @FocusState private var listFocused: Bool
    @State private var isDropTargeted = false

    var body: some View {
        @Bindable var app = app
        @Bindable var search = search

        NavigationSplitView {
            SidebarView()
                .navigationSplitViewColumnWidth(min: 180, ideal: 220, max: 320)
        } content: {
            DocumentListView(listFocused: $listFocused, onExit: { searchFocused = true })
                .navigationSplitViewColumnWidth(min: 300, ideal: 400, max: 600)
        } detail: {
            if let doc = search.selectedDocument {
                DocumentDetailView(document: doc)
                    .id(doc.id)
            } else {
                ContentUnavailableView(
                    L("Kein Dokument ausgewählt", "No Document Selected"),
                    systemImage: "doc.text.magnifyingglass",
                    description: Text(L("Suche oben rechts (⌘F) und wähle ein Dokument aus.\nMit \(GlobalHotKey.displayString) springst du von überall direkt in die Suche.",
                                       "Search at the top right (⌘F) and pick a document.\nPress \(GlobalHotKey.displayString) anywhere to jump straight into the search."))
                )
            }
        }
        .searchable(text: $search.text, placement: .toolbar, prompt: L("Dokumente durchsuchen", "Search documents"))
        .searchFocused($searchFocused)
        .onSubmit(of: .search) {
            search.submit()
            listFocused = true
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    app.showImporter = true
                } label: {
                    Label(L("Dokumente hinzufügen", "Add Documents"), systemImage: "plus")
                }
                .help(L("Dokumente hinzufügen (⌘O) – oder Dateien ins Fenster ziehen", "Add documents (⌘O), or drop files onto the window"))
            }
        }
        .fileImporter(
            isPresented: $app.showImporter,
            allowedContentTypes: [.pdf, .image, .plainText, .item],
            allowsMultipleSelection: true
        ) { result in
            if case .success(let urls) = result { app.queueUploads(urls) }
        }
        .sheet(item: $app.uploadSession) { session in
            UploadView(session: session)
        }
        .dropDestination(for: URL.self) { urls, _ in
            app.queueUploads(urls)
            return true
        } isTargeted: { isDropTargeted = $0 }
        .overlay {
            if isDropTargeted {
                DropOverlay()
            }
        }
        .onChange(of: app.searchFocusRequest) { searchFocused = true }
        .task {
            await app.reloadAll()
            searchFocused = true
        }
    }
}

private struct DropOverlay: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16)
                .fill(.green.opacity(0.08))
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(.green, style: StrokeStyle(lineWidth: 3, dash: [10, 6]))
            VStack(spacing: 10) {
                Image(systemName: "tray.and.arrow.down.fill")
                    .font(.system(size: 44))
                Text(L("Loslassen, um zu Paperless hinzuzufügen", "Drop to add to Paperless"))
                    .font(.title3.weight(.semibold))
            }
            .foregroundStyle(.green)
        }
        .padding(12)
        .allowsHitTesting(false)
    }
}
