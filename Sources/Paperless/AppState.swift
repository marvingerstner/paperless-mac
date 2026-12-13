import AppKit
import Foundation
import Observation

@Observable @MainActor
final class AppState {
    static let shared = AppState()

    var api: PaperlessAPI? {
        didSet { search.api = api }
    }
    var serverURL: String = UserDefaults.standard.string(forKey: "serverURL") ?? ""

    var tags: [Tag] = []
    var correspondents: [NamedObject] = []
    var documentTypes: [NamedObject] = []
    private(set) var tagsByID: [Int: Tag] = [:]
    private(set) var correspondentNames: [Int: String] = [:]
    private(set) var documentTypeNames: [Int: String] = [:]

    let search = SearchModel()
    let lock = AppLock()

    /// Files opened while the app was locked; offered for upload right after unlocking.
    private var pendingUploads: [URL] = []

    var showImporter = false
    var uploadSession: UploadSession?
    var errorMessage: String?
    /// Incremented to move keyboard focus into the search field.
    var searchFocusRequest = 0
    var openMainWindow: (() -> Void)?

    var hotKeyEnabled: Bool = UserDefaults.standard.object(forKey: "hotKeyEnabled") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(hotKeyEnabled, forKey: "hotKeyEnabled")
            updateHotKey()
        }
    }

    init() {
        let env = ProcessInfo.processInfo.environment
        if let rawURL = env["PAPERLESS_URL"], let base = PaperlessAPI.normalize(rawURL), let token = env["PAPERLESS_TOKEN"] {
            // For scripting/testing: connect without touching keychain or saved settings.
            serverURL = base
            api = PaperlessAPI(baseURL: base, token: token)
            search.api = api
        } else if let base = PaperlessAPI.normalize(serverURL), let token = Keychain.load(account: base) {
            api = PaperlessAPI(baseURL: base, token: token)
            search.api = api
        }
        GlobalHotKey.shared.action = { [weak self] in self?.bringToFront() }
        updateHotKey()
    }

    // MARK: Session

    func login(server: String, token: String) {
        guard let base = PaperlessAPI.normalize(server) else { return }
        Keychain.save(token, account: base)
        UserDefaults.standard.set(base, forKey: "serverURL")
        serverURL = base
        api = PaperlessAPI(baseURL: base, token: token)
        Task { await reloadAll() }
    }

    /// For a forgotten PIN or password: removes the lock and signs out, so the token is gone too.
    func resetLockAndSignOut() {
        logout()
        pendingUploads = []
        lock.disable()
    }

    func unlocked() {
        let files = pendingUploads
        pendingUploads = []
        if !files.isEmpty { queueUploads(files) }
    }

    func logout() {
        if let api { Keychain.delete(account: api.baseURL) }
        api = nil
        tags = []; correspondents = []; documentTypes = []
        search.reset()
    }

    func reloadAll() async {
        search.refresh()
        await loadMetadata()
    }

    func loadMetadata() async {
        guard let api else { return }
        do {
            async let t = api.tags()
            async let c = api.correspondents()
            async let d = api.documentTypes()
            let (tags, correspondents, types) = try await (t, c, d)
            self.tags = tags.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            self.correspondents = correspondents.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            self.documentTypes = types.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            tagsByID = Dictionary(uniqueKeysWithValues: tags.map { ($0.id, $0) })
            correspondentNames = Dictionary(uniqueKeysWithValues: correspondents.map { ($0.id, $0.name) })
            documentTypeNames = Dictionary(uniqueKeysWithValues: types.map { ($0.id, $0.name) })
        } catch {
            if case APIError.unauthorized = error { errorMessage = error.localizedDescription }
        }
    }

    func tagList(for doc: Document) -> [Tag] { doc.tags.compactMap { tagsByID[$0] } }
    func correspondentName(_ id: Int?) -> String? { id.flatMap { correspondentNames[$0] } }
    func documentTypeName(_ id: Int?) -> String? { id.flatMap { documentTypeNames[$0] } }

    // MARK: Uploads

    func queueUploads(_ urls: [URL]) {
        let files = urls.filter { url in
            var isDir: ObjCBool = false
            return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) && !isDir.boolValue
        }
        guard !files.isEmpty, api != nil else { return }
        if lock.isLocked {
            pendingUploads += files
            return
        }
        if let session = uploadSession, !session.isRunning, !session.isFinished {
            session.add(files)
        } else {
            uploadSession = UploadSession(files: files)
        }
    }

    // MARK: Document actions

    func open(_ doc: Document, original: Bool = false) {
        guard let api else { return }
        Task {
            do {
                let (data, filename) = try await api.download(id: doc.id, original: original)
                let dir = FileManager.default.temporaryDirectory
                    .appendingPathComponent("PaperlessClient/\(doc.id)", isDirectory: true)
                try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                let url = dir.appendingPathComponent(filename)
                try data.write(to: url)
                NSWorkspace.shared.open(url)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func saveAs(_ doc: Document, original: Bool = false) {
        guard let api else { return }
        Task {
            do {
                let (data, filename) = try await api.download(id: doc.id, original: original)
                let panel = NSSavePanel()
                panel.nameFieldStringValue = filename
                panel.canCreateDirectories = true
                guard panel.runModal() == .OK, let url = panel.url else { return }
                try data.write(to: url)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func openInBrowser(_ doc: Document) {
        if let url = api?.webURL(documentID: doc.id) { NSWorkspace.shared.open(url) }
    }

    func copyLink(_ doc: Document) {
        guard let url = api?.webURL(documentID: doc.id) else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(url.absoluteString, forType: .string)
    }

    // MARK: Global hotkey (⌃⌥P)

    private func updateHotKey() {
        if hotKeyEnabled { GlobalHotKey.shared.register() } else { GlobalHotKey.shared.unregister() }
    }

    func bringToFront() {
        NSApp.activate(ignoringOtherApps: true)
        let window = NSApp.windows.first { $0.identifier?.rawValue.hasPrefix("main") == true }
        if let window {
            if window.isMiniaturized { window.deminiaturize(nil) }
            window.makeKeyAndOrderFront(nil)
        } else {
            openMainWindow?()
        }
        searchFocusRequest += 1
    }
}
