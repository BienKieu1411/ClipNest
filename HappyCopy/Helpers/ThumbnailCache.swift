//
//  ThumbnailCache.swift
//  In-memory cache of small row thumbnails so drawing never decodes full images.
//

import AppKit

final class ThumbnailCache {
    static let shared = ThumbnailCache()

    private let cache = NSCache<NSUUID, NSImage>()

    private init() {
        cache.countLimit = 200
    }

    func thumbnail(for item: ClipboardItem, store: ClipboardStore) -> NSImage? {
        let key = item.id as NSUUID
        if let hit = cache.object(forKey: key) { return hit }
        guard let data = store.thumbnailData(for: item), let image = NSImage(data: data) else { return nil }
        cache.setObject(image, forKey: key)
        return image
    }

    /// Full-size image for the preview popover only; deliberately not cached.
    func fullImage(for item: ClipboardItem, store: ClipboardStore) -> NSImage? {
        store.imageData(for: item).flatMap { NSImage(data: $0) }
    }

    func remove(_ id: UUID) {
        cache.removeObject(forKey: id as NSUUID)
    }
}
