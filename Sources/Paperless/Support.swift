import AppKit
import Carbon.HIToolbox

/// In-memory thumbnail cache with request de-duplication.
actor ThumbnailCache {
    static let shared = ThumbnailCache()

    private let cache = NSCache<NSNumber, NSImage>()
    private var inFlight: [Int: Task<NSImage?, Never>] = [:]

    init() { cache.countLimit = 600 }

    func image(for id: Int, api: PaperlessAPI) async -> NSImage? {
        if let img = cache.object(forKey: id as NSNumber) { return img }
        if let running = inFlight[id] { return await running.value }
        let task = Task<NSImage?, Never> {
            guard let data = try? await api.thumbnail(id: id) else { return nil }
            return NSImage(data: data)
        }
        inFlight[id] = task
        let img = await task.value
        inFlight[id] = nil
        if let img { cache.setObject(img, forKey: id as NSNumber) }
        return img
    }

    func clear() { cache.removeAllObjects() }
}

/// System-wide shortcut ⌃⌥P that brings the app to the front with the search field focused.
/// Uses Carbon hot keys, which need no accessibility permission.
final class GlobalHotKey {
    static let shared = GlobalHotKey()

    var action: (() -> Void)?
    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?

    static let displayString = "⌃⌥P"

    func register() {
        unregister()
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            DispatchQueue.main.async { GlobalHotKey.shared.action?() }
            return noErr
        }, 1, &spec, nil, &handlerRef)
        let id = EventHotKeyID(signature: OSType(0x5050_4C53), id: 1) // "PPLS"
        RegisterEventHotKey(UInt32(kVK_ANSI_P), UInt32(controlKey | optionKey), id,
                            GetApplicationEventTarget(), 0, &hotKeyRef)
    }

    func unregister() {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        if let handlerRef { RemoveEventHandler(handlerRef) }
        hotKeyRef = nil
        handlerRef = nil
    }
}
