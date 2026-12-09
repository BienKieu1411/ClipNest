//
//  ClipboardStore.swift
//  Owns clipboard history: ordering, pins, dedupe, limits and on-disk persistence.
//  Layout: <directory>/items.json, images/<file>, thumbs/<file>.
//

import Foundation
import Combine
import ImageIO
import UniformTypeIdentifiers

final class ClipboardStore: ObservableObject {
    @Published private(set) var items: [ClipboardItem] = []
    /// Applied on every add and unpin, counting unpinned items only.
    var maxItems = Int.max

    private let directory: URL
    private let imagesDir: URL
    private let thumbsDir: URL
    private let itemsURL: URL
    private let saveDelay: TimeInterval
    private let ioQueue = DispatchQueue(label: "clipnest.store.io", qos: .utility)
    private var pendingSave: DispatchWorkItem?

    init(directory: URL, saveDelay: TimeInterval = 0.5) {
        self.directory = directory
        self.imagesDir = directory.appendingPathComponent("images", isDirectory: true)
        self.thumbsDir = directory.appendingPathComponent("thumbs", isDirectory: true)
        self.itemsURL = directory.appendingPathComponent("items.json")
        self.saveDelay = saveDelay

        let fm = FileManager.default
        for dir in [directory, imagesDir, thumbsDir] {
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        if load() { removeOrphanFiles() }
    }

    // MARK: - Mutations

    @discardableResult
    func add(_ draft: ClipboardDraft, source: SourceApp?) -> ClipboardItem {
        let built = build(draft, source: source)

        if let index = items.firstIndex(where: { $0.contentHash == built.contentHash && $0.type == built.type }) {
            // Duplicate: keep the existing item (and its files), refresh it and move it to the top.
            var existing = items.remove(at: index)
            existing.timestamp = Date()
            if let source {
                existing.sourceAppName = source.name
                existing.sourceBundleID = source.bundleID
            }
            discardFiles(of: built)
            insertAtTop(existing)
            enforceLimits(maxItems: maxItems, autoDeleteDays: 0)
            scheduleSave()
            return existing
        }

        insertAtTop(built)
        enforceLimits(maxItems: maxItems, autoDeleteDays: 0)
        scheduleSave()
        return built
    }

    /// Merges archived items: ones already present (same type and content hash) are skipped, the rest keep
    /// their pin flag, time and source app.
    func importItems(_ archived: [ArchivedItem]) {
        for a in archived {
            let i = a.item
            if items.contains(where: { $0.contentHash == i.contentHash && $0.type == i.type }) { continue }
            let draft: ClipboardDraft
            switch i.type {
            case .text: draft = .text(i.text ?? "")
            case .url: draft = .url(i.text ?? "")
            case .image:
                guard let data = a.imageData else { continue }
                draft = .image(data, format: i.imageFormat, compressed: i.isCompressed, width: i.imageWidth ?? 0, height: i.imageHeight ?? 0)
            }
            let added = add(draft, source: nil)
            guard let index = items.firstIndex(where: { $0.id == added.id }) else { continue }
            items[index].pinned = i.pinned
            items[index].timestamp = i.timestamp
            items[index].sourceAppName = i.sourceAppName
            items[index].sourceBundleID = i.sourceBundleID
        }
        items.sort { a, b in a.pinned != b.pinned ? a.pinned : a.timestamp > b.timestamp }
        scheduleSave()
    }

    /// Moves an existing item to the top of its section (pinned stay above unpinned) and refreshes its time.
    func bump(_ id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        var item = items.remove(at: index)
        item.timestamp = Date()
        insertAtTop(item)
        scheduleSave()
    }

    func togglePin(_ id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].pinned.toggle()
        // Stable partition: pinned first, relative order otherwise unchanged.
        items = items.filter { $0.pinned } + items.filter { !$0.pinned }
        enforceLimits(maxItems: maxItems, autoDeleteDays: 0)
        scheduleSave()
    }

    func delete(_ id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        discardFiles(of: items.remove(at: index))
        scheduleSave()
    }

    /// Removes unpinned items copied at or after `date` ("clear the last N minutes").
    func deleteUnpinned(since date: Date) {
        let drop = items.filter { !$0.pinned && $0.timestamp >= date }
        guard !drop.isEmpty else { return }
        drop.forEach(discardFiles(of:))
        items = items.filter { $0.pinned || $0.timestamp < date }
        scheduleSave()
    }

    func clearUnpinned() {
        let (keep, drop) = (items.filter { $0.pinned }, items.filter { !$0.pinned })
        drop.forEach(discardFiles(of:))
        items = keep
        scheduleSave()
    }

    /// `maxItems` counts unpinned items only; pinned items are never removed here.
    func enforceLimits(maxItems: Int, autoDeleteDays: Int, now: Date = Date()) {
        var kept: [ClipboardItem] = []
        var dropped: [ClipboardItem] = []
        var unpinnedKept = 0
        let cutoff = autoDeleteDays > 0 ? now.addingTimeInterval(-Double(autoDeleteDays) * 86_400) : nil

        for item in items {
            if item.pinned { kept.append(item); continue }
            let tooOld = cutoff.map { item.timestamp < $0 } ?? false
            if tooOld || unpinnedKept >= maxItems {
                dropped.append(item)
            } else {
                kept.append(item)
                unpinnedKept += 1
            }
        }

        guard !dropped.isEmpty else { return }
        dropped.forEach(discardFiles(of:))
        items = kept
        scheduleSave()
    }

    // MARK: - Files

    func imageData(for item: ClipboardItem) -> Data? {
        guard let file = item.imageFile else { return nil }
        return try? Data(contentsOf: imagesDir.appendingPathComponent(file))
    }

    func thumbnailData(for item: ClipboardItem) -> Data? {
        guard let file = item.thumbFile else { return nil }
        return try? Data(contentsOf: thumbsDir.appendingPathComponent(file))
    }

    // MARK: - Persistence

    /// Writes immediately and waits for the write to finish.
    func flush() {
        pendingSave?.cancel()
        pendingSave = nil
        let data = try? JSONEncoder().encode(items)
        ioQueue.sync { Self.write(data, to: itemsURL) }
    }

    private func scheduleSave() {
        pendingSave?.cancel()
        if saveDelay <= 0 { flush(); return }
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            // Encode on the IO queue too: with large text items it is the slow part.
            let snapshot = self.items
            let url = self.itemsURL
            self.ioQueue.async { Self.write(try? JSONEncoder().encode(snapshot), to: url) }
        }
        pendingSave = work
        DispatchQueue.main.asyncAfter(deadline: .now() + saveDelay, execute: work)
    }

    /// Returns false when items.json existed but could not be read (it is then kept as items.json.bad).
    private func load() -> Bool {
        guard let data = try? Data(contentsOf: itemsURL) else { return true }
        do {
            items = try JSONDecoder().decode([ClipboardItem].self, from: data)
            return true
        } catch {
            // Never overwrite an earlier backup of a corrupt file.
            var bad = directory.appendingPathComponent("items.json.bad")
            if FileManager.default.fileExists(atPath: bad.path) {
                bad = directory.appendingPathComponent("items.json.bad-\(Int(Date().timeIntervalSince1970))")
            }
            try? FileManager.default.moveItem(at: itemsURL, to: bad)
            items = []
            return false
        }
    }

    /// Files nothing points to (a crash or quit before the debounced save leaves them behind).
    private func removeOrphanFiles() {
        let fm = FileManager.default
        let images = Set(items.compactMap(\.imageFile))
        let thumbs = Set(items.compactMap(\.thumbFile))
        for (dir, keep) in [(imagesDir, images), (thumbsDir, thumbs)] {
            for name in (try? fm.contentsOfDirectory(atPath: dir.path)) ?? [] where !keep.contains(name) {
                try? fm.removeItem(at: dir.appendingPathComponent(name))
            }
        }
    }

    private nonisolated static func write(_ data: Data?, to url: URL) {
        guard let data else { return }
        try? data.write(to: url, options: .atomic)
    }

    // MARK: - Building items

    private func insertAtTop(_ item: ClipboardItem) {
        let pinnedCount = items.prefix(while: { $0.pinned }).count
        items.insert(item, at: item.pinned ? 0 : pinnedCount)
    }

    private func build(_ draft: ClipboardDraft, source: SourceApp?) -> ClipboardItem {
        switch draft {
        case .text(let text):
            return textItem(.text, text, source: source, preview: String(text.prefix(ClipboardItem.textPreviewLimit)))
        case .url(let url):
            let host = URL(string: url)?.host ?? url
            return textItem(.url, url, source: source, preview: host)
        case .image(let data, let format, let compressed, let width, let height):
            let id = UUID()
            let ext = compressed ? "jpg" : "png"
            let imageFile = "\(id.uuidString).\(ext)"
            let thumbFile = "\(id.uuidString).png"
            try? data.write(to: imagesDir.appendingPathComponent(imageFile), options: .atomic)
            var thumbName: String? = nil
            if let thumb = Self.makeThumbnail(from: data, maxPixel: 256) {
                try? thumb.write(to: thumbsDir.appendingPathComponent(thumbFile), options: .atomic)
                thumbName = thumbFile
            }

            let normalized = format.map(normalizeImageFormat)
            var preview = normalized.map { "\($0) \(width)x\(height)" } ?? String(localized: "Image \(width)x\(height)")
            if compressed { preview += " (\(String(localized: "Compressed")))" }

            return ClipboardItem(
                id: id, type: .image, timestamp: Date(), pinned: false,
                text: nil, contentHash: CaptureFilter.contentHash(data),
                searchText: SearchFolding.fold(preview), previewText: preview,
                sourceAppName: source?.name, sourceBundleID: source?.bundleID,
                imageFile: imageFile, thumbFile: thumbName,
                imageWidth: width, imageHeight: height, imageFormat: normalized, isCompressed: compressed)
        }
    }

    private func textItem(_ type: ClipboardItemType, _ text: String, source: SourceApp?, preview: String) -> ClipboardItem {
        ClipboardItem(
            id: UUID(), type: type, timestamp: Date(), pinned: false,
            text: text, contentHash: CaptureFilter.contentHash(Data(text.utf8)),
            searchText: SearchFolding.fold(String(text.prefix(ClipboardItem.searchTextLimit))), previewText: preview,
            sourceAppName: source?.name, sourceBundleID: source?.bundleID,
            imageFile: nil, thumbFile: nil, imageWidth: nil, imageHeight: nil, imageFormat: nil, isCompressed: false)
    }

    private func discardFiles(of item: ClipboardItem) {
        if let f = item.imageFile { try? FileManager.default.removeItem(at: imagesDir.appendingPathComponent(f)) }
        if let f = item.thumbFile { try? FileManager.default.removeItem(at: thumbsDir.appendingPathComponent(f)) }
    }

    /// Decodes straight to a small bitmap with ImageIO; never builds a full-size NSImage.
    private nonisolated static func makeThumbnail(from data: Data, maxPixel: Int) -> Data? {
        guard let src = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, options as CFDictionary) else { return nil }
        let out = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(out, UTType.png.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dest, cg, nil)
        return CGImageDestinationFinalize(dest) ? out as Data : nil
    }
}
