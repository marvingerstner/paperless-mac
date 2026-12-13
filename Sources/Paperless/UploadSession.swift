import Foundation
import Observation

@Observable @MainActor
final class UploadSession: Identifiable {
    enum Status: Equatable {
        case waiting
        case uploading
        case processing
        case done(documentID: Int?)
        case failed(String)

        var label: String {
            switch self {
            case .waiting: L("Bereit", "Ready")
            case .uploading: L("Wird hochgeladen …", "Uploading …")
            case .processing: L("Wird von Paperless verarbeitet …", "Being processed by Paperless …")
            case .done: L("Fertig", "Done")
            case .failed(let msg): msg
            }
        }
    }

    struct Item: Identifiable {
        let id = UUID()
        let url: URL
        var status: Status = .waiting
    }

    let id = UUID()
    var items: [Item]
    var title = ""
    var correspondent: Int?
    var documentType: Int?
    var tags: Set<Int> = []
    private(set) var isRunning = false
    private(set) var isFinished = false

    init(files: [URL]) {
        items = files.map { Item(url: $0) }
    }

    func add(_ files: [URL]) {
        let known = Set(items.map(\.url))
        items += files.filter { !known.contains($0) }.map { Item(url: $0) }
    }

    func remove(_ item: Item) {
        items.removeAll { $0.id == item.id }
    }

    var succeededCount: Int {
        items.filter { if case .done = $0.status { true } else { false } }.count
    }

    func start(api: PaperlessAPI, onDocumentAdded: @escaping () -> Void) {
        guard !isRunning else { return }
        isRunning = true
        let singleTitle = items.count == 1 ? title.trimmingCharacters(in: .whitespaces) : nil
        Task {
            await withTaskGroup(of: Void.self) { group in
                for index in items.indices {
                    group.addTask { await self.process(index: index, api: api, title: singleTitle, onDocumentAdded: onDocumentAdded) }
                }
            }
            isRunning = false
            isFinished = true
        }
    }

    private func process(index: Int, api: PaperlessAPI, title: String?, onDocumentAdded: @escaping () -> Void) async {
        items[index].status = .uploading
        do {
            let taskID = try await api.upload(
                file: items[index].url,
                title: title,
                correspondent: correspondent,
                documentType: documentType,
                tags: Array(tags)
            )
            items[index].status = .processing
            // Poll the consumer task for up to ~10 minutes.
            for attempt in 0..<300 {
                try await Task.sleep(for: .seconds(attempt < 10 ? 1 : 2))
                guard let task = try? await api.task(id: taskID) else { continue }
                switch task.status {
                case "SUCCESS":
                    items[index].status = .done(documentID: task.relatedDocument)
                    onDocumentAdded()
                    return
                case "FAILURE", "REVOKED":
                    items[index].status = .failed(task.result ?? L("Verarbeitung fehlgeschlagen", "Processing failed"))
                    return
                default:
                    continue
                }
            }
            items[index].status = .failed(L("Zeitüberschreitung – Paperless verarbeitet die Datei evtl. noch.", "Timed out. Paperless may still be processing the file."))
        } catch {
            items[index].status = .failed(error.localizedDescription)
        }
    }
}
