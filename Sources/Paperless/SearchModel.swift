import Foundation
import Observation

@Observable @MainActor
final class SearchModel {
    var api: PaperlessAPI?

    var text = "" {
        didSet { if text != oldValue { schedule(debounce: true) } }
    }
    var mode: SearchMode = SearchMode(rawValue: UserDefaults.standard.string(forKey: "searchMode") ?? "") ?? .fullText {
        didSet {
            UserDefaults.standard.set(mode.rawValue, forKey: "searchMode")
            if mode != oldValue && !text.isEmpty { schedule(debounce: false) }
        }
    }
    var filter: SidebarItem? = .all {
        didSet { if filter != oldValue { schedule(debounce: false) } }
    }
    var sort: SortOrder = .relevance {
        didSet { if sort != oldValue { schedule(debounce: false) } }
    }

    var selection: Int? {
        didSet {
            if let selection, let doc = documents.first(where: { $0.id == selection }) {
                selectedDocument = doc
            }
        }
    }
    /// Stays visible while a new search is running, even if it is no longer in the list.
    var selectedDocument: Document?

    private(set) var documents: [Document] = []
    private(set) var totalCount = 0
    private(set) var isLoading = false
    private(set) var error: String?
    private(set) var hasLoaded = false

    private var page = 1
    private var hasMore = false
    private var generation = 0
    private var task: Task<Void, Never>?

    var query: DocumentQuery {
        DocumentQuery(text: text, mode: mode, filter: filter ?? .all, sort: sort)
    }

    func refresh() { schedule(debounce: false) }

    func reset() {
        task?.cancel()
        documents = []
        totalCount = 0
        selection = nil
        selectedDocument = nil
        hasLoaded = false
        text = ""
    }

    /// Return in the search field: search immediately and select the first hit.
    func submit() {
        task?.cancel()
        task = Task {
            await load(reset: true)
            if let first = documents.first { selection = first.id }
        }
    }

    private func schedule(debounce: Bool) {
        task?.cancel()
        task = Task {
            if debounce {
                try? await Task.sleep(for: .milliseconds(220))
                if Task.isCancelled { return }
            }
            await load(reset: true)
        }
    }

    func loadMoreIfNeeded(after doc: Document) {
        guard hasMore, !isLoading, doc.id == documents.last?.id else { return }
        task = Task { await load(reset: false) }
    }

    private func load(reset: Bool) async {
        guard let api else { return }
        generation += 1
        let gen = generation
        let nextPage = reset ? 1 : page + 1
        isLoading = true
        defer { if gen == generation { isLoading = false } }
        do {
            let result = try await api.documents(query, page: nextPage)
            guard gen == generation, !Task.isCancelled else { return }
            if reset {
                documents = result.results
            } else {
                let known = Set(documents.map(\.id))
                documents += result.results.filter { !known.contains($0.id) }
            }
            page = nextPage
            totalCount = result.count
            hasMore = result.next != nil
            error = nil
            hasLoaded = true
        } catch is CancellationError {
        } catch let e as URLError where e.code == .cancelled {
        } catch {
            guard gen == generation else { return }
            self.error = error.localizedDescription
            if reset { documents = [] }
            hasLoaded = true
        }
    }
}
