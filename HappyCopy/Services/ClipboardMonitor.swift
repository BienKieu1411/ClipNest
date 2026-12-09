//
//  ClipboardMonitor.swift
//  HappyCopy
//
//  Created by Nguyen Huy Hoang on 3/11/25.
//

import AppKit
import Combine
import UserNotifications

class ClipboardMonitor: ObservableObject {
    let store: ClipboardStore

    var items: [ClipboardItem] { store.items }

    /// Pause / "ignore next copy" state; `isPaused` mirrors it for the UI and menu-bar icon.
    private(set) var pause = RecordingPause()
    @Published private(set) var isPaused = false
    @Published private(set) var ignoreNextArmed = false

    private var timer: Timer?
    private var maintenanceTimer: Timer?
    private var lastChangeCount: Int
    private var hasNotifiedNearMax = false
    private var cancellables = Set<AnyCancellable>()

    init(store: ClipboardStore) {
        self.store = store
        self.lastChangeCount = NSPasteboard.general.changeCount

        // Views observe the monitor, so forward store changes.
        store.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)

        let settings = AppSettings.shared
        settings.$maxItems.dropFirst()
            .merge(with: settings.$autoDeleteAfterDays.dropFirst())
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.enforceLimits() }
            .store(in: &cancellables)

        enforceLimits()
        maintenanceTimer = Timer.scheduledTimer(withTimeInterval: 3_600, repeats: true) { [weak self] _ in
            self?.enforceLimits()
        }
    }

    private func enforceLimits() {
        let settings = AppSettings.shared
        store.maxItems = settings.maxItems
        store.enforceLimits(maxItems: settings.maxItems, autoDeleteDays: settings.autoDeleteAfterDays)
    }

    private var sleepObservers: [NSObjectProtocol] = []

    func startMonitoring() {
        stopMonitoring()
        let t = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.syncPauseState()
            self?.checkClipboard()
        }
        t.tolerance = 0.2
        RunLoop.main.add(t, forMode: .common)   // keep polling while menus/popovers track events
        timer = t
        observeSleep()
    }

    /// No polling while the Mac or its screen sleeps; one check right after waking catches anything copied meanwhile.
    private func observeSleep() {
        guard sleepObservers.isEmpty else { return }
        let nc = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification] {
            sleepObservers.append(nc.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.stopMonitoring() }
            })
        }
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification] {
            sleepObservers.append(nc.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.startMonitoring() }
            })
        }
    }

    func stopMonitoring() {
        timer?.invalidate()
        timer = nil
    }

    // MARK: - Pause

    func pauseFor(minutes: Int) {
        pause.until = Date().addingTimeInterval(Double(minutes) * 60)
        syncPauseState()
    }

    func pauseUntilResumed() {
        pause.until = .distantFuture
        syncPauseState()
    }

    func resume() {
        pause.until = nil
        syncPauseState()
    }

    func ignoreNextCopy() {
        pause.ignoreNext = true
        syncPauseState()
    }

    func cancelIgnoreNext() {
        pause.ignoreNext = false
        syncPauseState()
    }

    /// "Clear the last N minutes"; pinned items stay.
    func clearLast(minutes: Int) {
        store.deleteUnpinned(since: Date().addingTimeInterval(-Double(minutes) * 60))
    }

    private func syncPauseState() {
        let paused = pause.isPaused()
        if paused != isPaused { isPaused = paused }
        if pause.ignoreNext != ignoreNextArmed { ignoreNextArmed = pause.ignoreNext }
    }

    // MARK: - Capture

    private func checkClipboard() {
        let pasteboard = NSPasteboard.general
        guard pasteboard.changeCount != lastChangeCount else { return }
        lastChangeCount = pasteboard.changeCount

        if pause.consumeIfSkipping() {
            syncPauseState()
            return
        }

        let types = pasteboard.types ?? []
        let front = NSWorkspace.shared.frontmostApplication
        let rules = AppSettings.shared.captureRules
        guard rules.allows(pasteboardTypes: types.map(\.rawValue), frontmostBundleID: front?.bundleIdentifier) else {
            return
        }

        let source = front.flatMap { app -> SourceApp? in
            guard let id = app.bundleIdentifier else { return nil }
            return SourceApp(name: app.localizedName ?? id, bundleID: id)
        }

        // Only real file URLs: a copied web link also reads as an NSURL.
        let fileURLs = (pasteboard.readObjects(forClasses: [NSURL.self],
                                               options: [.urlReadingFileURLsOnly: true]) as? [URL]) ?? []
        let hasImage = types.contains(.png) || types.contains(.tiff)
        let string = pasteboard.string(forType: .string)

        switch CaptureFilter.chooseKind(hasFileURLs: !fileURLs.isEmpty, string: string, hasImage: hasImage) {
        case .files:
            handleFileURLs(fileURLs, source: source, rules: rules)
        case .text:
            guard let text = string, rules.allows(text: text) else { return }
            let isURL = CaptureFilter.isURL(text)
            guard rules.allows(kind: isURL ? .url : .text) else { return }
            store.add(isURL ? .url(text) : .text(text), source: source)
        case .image:
            guard rules.allows(kind: .image) else { return }
            if let data = pasteboard.data(forType: .png) ?? pasteboard.data(forType: .tiff),
               let image = NSImage(data: data) {
                addImage(image, format: nil, source: source)
            }
        case .none:
            return
        }

        checkNearMaxItems()
    }

    private func addImage(_ image: NSImage, format: String?, source: SourceApp?) {
        guard let encoded = ImageEncoding.encode(image) else { return }
        store.add(.image(encoded.data, format: format, compressed: encoded.compressed,
                         width: encoded.width, height: encoded.height), source: source)
    }

    private func handleFileURLs(_ urls: [URL], source: SourceApp?, rules: CaptureRules) {
        let imageFiles = urls.filter { isImageFile($0) }

        if !imageFiles.isEmpty {
            guard rules.allows(kind: .image) else { return }
            for url in imageFiles {
                if let image = NSImage(contentsOf: url) {
                    addImage(image, format: url.pathExtension, source: source)
                }
            }
        } else {
            let names = urls.map { $0.lastPathComponent }.joined(separator: "\n")
            guard rules.allows(kind: .text), rules.allows(text: names) else { return }
            store.add(.text(names), source: source)
        }
    }

    private func isImageFile(_ url: URL) -> Bool {
        let imageExtensions = [
            "png", "jpg", "jpeg", "gif", "bmp",
            "tiff", "tif", "heic", "heif", "webp",
            "ico", "icns", "svg", "raw", "cr2", "nef"
        ]
        return imageExtensions.contains(url.pathExtension.lowercased())
    }

    private func checkNearMaxItems() {
        let max = AppSettings.shared.maxItems
        let count = store.items.filter { !$0.pinned }.count
        let decision = CaptureFilter.nearFullDecision(count: count, max: max, alreadyNotified: hasNotifiedNearMax)
        hasNotifiedNearMax = decision.notified

        if decision.notify && AppSettings.shared.showNotifications {
            showNotification(
                title: AppInfo.name,
                body: String(localized: "Your clipboard is nearly full (\(count) / \(max) items). Consider clearing some to free up space.")
            )
        }
    }

    // MARK: - Actions

    func copyItem(_ item: ClipboardItem) {
        // A missing image file must not wipe what is currently on the clipboard.
        if item.type == .image, store.imageData(for: item).flatMap({ NSImage(data: $0) }) == nil { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()

        switch item.type {
        case .text, .url:
            if let text = item.text {
                pasteboard.setString(text, forType: .string)
            }
        case .image:
            if let data = store.imageData(for: item), let image = NSImage(data: data) {
                pasteboard.writeObjects([image])
            }
        }

        lastChangeCount = pasteboard.changeCount
        store.bump(item.id)
    }

    // MARK: - Multi-select and stack

    /// Joins text/URL items (images skipped) in the given order and copies the result as one new item.
    @discardableResult
    func copyJoined(_ items: [ClipboardItem], separator: JoinSeparator) -> Bool {
        let texts = items.compactMap { $0.type == .image ? nil : $0.text }
        guard !texts.isEmpty else { return false }
        let joined = separator.join(texts)
        let added = store.add(CaptureFilter.isURL(joined) ? .url(joined) : .text(joined), source: nil)
        copyItem(added)
        return true
    }

    @Published private(set) var stack: PasteStack?

    func startStack(_ items: [ClipboardItem]) {
        let ids = items.filter { $0.type != .image }.map(\.id)
        stack = ids.isEmpty ? nil : PasteStack(ids: ids)
    }

    func stopStack() { stack = nil }

    /// Copies the next live item of the stack (without moving it in history). Returns false when finished.
    @discardableResult
    func copyNextFromStack() -> Bool {
        guard var s = stack else { return false }
        defer { stack = s.isFinished ? nil : s }
        while let id = s.next() {
            guard let item = store.items.first(where: { $0.id == id }), let text = item.text else { continue }   // deleted meanwhile: skip
            let pasteboard = NSPasteboard.general
            pasteboard.clearContents()
            pasteboard.setString(text, forType: .string)
            lastChangeCount = pasteboard.changeCount
            return true
        }
        return false
    }

    /// Puts text on the pasteboard without recording it (snippets).
    func copyText(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        lastChangeCount = pasteboard.changeCount
    }

    /// Adds the transformed text as a new history item and copies it. False if it does not apply.
    @discardableResult
    func applyTransform(_ transform: TextTransform, to item: ClipboardItem) -> Bool {
        guard let text = item.text, let result = transform.apply(text) else { return false }
        let added = store.add(CaptureFilter.isURL(result) ? .url(result) : .text(result), source: item.sourceBundleID.flatMap { id in item.sourceAppName.map { SourceApp(name: $0, bundleID: id) } })
        copyItem(added)
        return true
    }

    func deleteItem(_ item: ClipboardItem) {
        ThumbnailCache.shared.remove(item.id)
        store.delete(item.id)
    }

    func clearAll() {
        store.items.forEach { ThumbnailCache.shared.remove($0.id) }
        store.clearUnpinned()
    }

    private func showNotification(title: String, body: String) {
        let notification = UNMutableNotificationContent()
        notification.title = title
        notification.body = body
        notification.sound = .default

        let request = UNNotificationRequest(identifier: UUID().uuidString, content: notification, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }
}
