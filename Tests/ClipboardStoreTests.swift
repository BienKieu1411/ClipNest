import Foundation
import AppKit

private func texts(_ s: ClipboardStore) -> [String] { s.items.map { $0.text ?? $0.previewText } }

private func makePNG(width: Int, height: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSColor.systemTeal.setFill()
    NSRect(x: 0, y: 0, width: width, height: height).fill()
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

func runClipboardStoreTests() {
    // dedupe moves to top and refreshes
    do {
        let s = ClipboardStore(directory: makeTempDir(), saveDelay: 0)
        s.add(.text("a"), source: nil); s.add(.text("b"), source: nil)
        expect(texts(s) == ["b", "a"], "newest first")
        s.add(.text("a"), source: nil)
        expect(texts(s) == ["a", "b"], "re-copy moves to top, no duplicate")
    }
    // pins stay on top, clearUnpinned keeps pins
    do {
        let s = ClipboardStore(directory: makeTempDir(), saveDelay: 0)
        s.add(.text("a"), source: nil)
        let b = s.add(.text("b"), source: nil)
        s.togglePin(b.id)
        s.add(.text("c"), source: nil)
        expect(texts(s) == ["b", "c", "a"], "pinned first, new unpinned right after pins")
        s.clearUnpinned()
        expect(texts(s) == ["b"], "clearUnpinned keeps pinned")
    }
    // limits
    do {
        let s = ClipboardStore(directory: makeTempDir(), saveDelay: 0)
        for t in ["a", "b", "c", "d"] { s.add(.text(t), source: nil) }   // d c b a
        let p = s.items.first { $0.text == "a" }!
        s.togglePin(p.id)                                                  // a d c b
        s.enforceLimits(maxItems: 2, autoDeleteDays: 0)
        expect(texts(s) == ["a", "d", "c"], "max counts unpinned only, keeps newest")
        s.enforceLimits(maxItems: 0, autoDeleteDays: 0)
        expect(texts(s) == ["a"], "maxItems 0 keeps only pinned (lowered below pin count)")
    }
    do {
        let s = ClipboardStore(directory: makeTempDir(), saveDelay: 0)
        s.add(.text("old"), source: nil)
        let pin = s.add(.text("pinned-old"), source: nil)
        s.togglePin(pin.id)
        s.enforceLimits(maxItems: 100, autoDeleteDays: 1, now: Date().addingTimeInterval(2 * 86_400))
        expect(texts(s) == ["pinned-old"], "auto-delete removes old unpinned, keeps pinned")
        s.enforceLimits(maxItems: 100, autoDeleteDays: 0, now: Date().addingTimeInterval(400 * 86_400))
        expect(texts(s) == ["pinned-old"], "autoDeleteDays 0 means never")
    }
    // persistence
    do {
        let dir = makeTempDir()
        let s = ClipboardStore(directory: dir, saveDelay: 0)
        s.add(.text("keep"), source: SourceApp(name: "Notes", bundleID: "com.apple.Notes"))
        let u = s.add(.url("https://example.com"), source: nil)
        s.togglePin(u.id)
        s.flush()
        let r = ClipboardStore(directory: dir, saveDelay: 0)
        expect(texts(r) == ["https://example.com", "keep"], "items restored in order")
        expect(r.items[0].pinned && r.items[0].type == .url, "pin and type restored")
        expect(r.items[1].sourceAppName == "Notes" && r.items[1].sourceBundleID == "com.apple.Notes", "source app restored")
        expect(!r.items[1].contentHash.isEmpty && r.items[1].searchText == "keep", "hash and searchText restored")
    }
    // images and thumbnails
    do {
        let dir = makeTempDir()
        let s = ClipboardStore(directory: dir, saveDelay: 0)
        let png = makePNG(width: 600, height: 400)
        let it = s.add(.image(png, format: nil, compressed: false, width: 600, height: 400), source: nil)
        expect(s.imageData(for: it) == png, "image bytes round-trip")
        let thumb = s.thumbnailData(for: it)
        expect(thumb != nil, "thumbnail exists")
        if let thumb, let rep = NSBitmapImageRep(data: thumb) {
            expect(rep.pixelsWide <= 256 && rep.pixelsWide > 0, "thumbnail at most 256 px wide (got \(rep.pixelsWide))")
        } else { expect(false, "thumbnail decodes") }
        expect(it.previewText.contains("600x400"), "preview shows size")
        let imgFile = dir.appendingPathComponent("images/\(it.imageFile!)")
        let thumbFile = dir.appendingPathComponent("thumbs/\(it.thumbFile!)")
        expect(FileManager.default.fileExists(atPath: imgFile.path), "image file written")
        s.delete(it.id)
        expect(!FileManager.default.fileExists(atPath: imgFile.path) && !FileManager.default.fileExists(atPath: thumbFile.path), "delete removes files")
    }
    // review focus 2: missing image file
    do {
        let dir = makeTempDir()
        let s = ClipboardStore(directory: dir, saveDelay: 0)
        let it = s.add(.image(makePNG(width: 20, height: 20), format: "PNG", compressed: false, width: 20, height: 20), source: nil)
        try? FileManager.default.removeItem(at: dir.appendingPathComponent("images/\(it.imageFile!)"))
        try? FileManager.default.removeItem(at: dir.appendingPathComponent("thumbs/\(it.thumbFile!)"))
        expect(s.imageData(for: it) == nil && s.thumbnailData(for: it) == nil, "missing files give nil, no crash")
        s.delete(it.id)
        expect(s.items.isEmpty, "item with missing files can be deleted")
    }
    // review focus 1: corrupt json
    do {
        let dir = makeTempDir()
        try? "{{".write(to: dir.appendingPathComponent("items.json"), atomically: true, encoding: .utf8)
        let s = ClipboardStore(directory: dir, saveDelay: 0)
        expect(s.items.isEmpty, "corrupt json starts empty")
        expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("items.json.bad").path), "corrupt file kept as items.json.bad")
    }

    // bump: move an existing item to the top without duplicating
    do {
        let s = ClipboardStore(directory: makeTempDir(), saveDelay: 0)
        for t in ["a", "b", "c"] { s.add(.text(t), source: nil) }   // c b a
        let a = s.items.first { $0.text == "a" }!
        s.bump(a.id)
        expect(texts(s) == ["a", "c", "b"], "bump moves to top")
        let b = s.items.first { $0.text == "b" }!
        s.togglePin(b.id)                                            // b a c
        let c = s.items.first { $0.text == "c" }!
        s.bump(c.id)
        expect(texts(s) == ["b", "c", "a"], "bump never goes above pinned items")
        s.bump(UUID())
        expect(s.items.count == 3, "bump of unknown id is a no-op")
    }

    // review #2: maxItems is enforced on every add and on unpin
    do {
        let s = ClipboardStore(directory: makeTempDir(), saveDelay: 0)
        s.maxItems = 2
        for t in ["a", "b", "c"] { s.add(.text(t), source: nil) }
        expect(texts(s) == ["c", "b"], "add trims to maxItems immediately (got \(texts(s)))")
        s.togglePin(s.items[0].id)                       // c pinned
        s.add(.text("d"), source: nil)
        s.add(.text("e"), source: nil)
        expect(texts(s) == ["c", "e", "d"], "pinned c does not count toward maxItems (got \(texts(s)))")

        let u = ClipboardStore(directory: makeTempDir(), saveDelay: 0)
        u.maxItems = 1
        let x = u.add(.text("x"), source: nil)
        u.togglePin(x.id)
        let y = u.add(.text("y"), source: nil)
        u.togglePin(y.id)
        u.add(.text("z"), source: nil)                   // y x pinned, z unpinned
        u.togglePin(x.id)                                // x unpinned again: unpinned = x, z -> trimmed to 1
        expect(u.items.filter { !$0.pinned }.count == 1, "unpin re-applies maxItems")
    }
    // review #3: files nothing points to are removed at launch, but never when items.json was corrupt
    do {
        let dir = makeTempDir()
        let s = ClipboardStore(directory: dir, saveDelay: 0)
        let it = s.add(.image(makePNG(width: 30, height: 30), format: nil, compressed: false, width: 30, height: 30), source: nil)
        s.flush()
        let strayImg = dir.appendingPathComponent("images/stray.png")
        let strayThumb = dir.appendingPathComponent("thumbs/stray.png")
        try? Data([1, 2, 3]).write(to: strayImg)
        try? Data([1, 2, 3]).write(to: strayThumb)
        _ = ClipboardStore(directory: dir, saveDelay: 0)
        expect(!FileManager.default.fileExists(atPath: strayImg.path) && !FileManager.default.fileExists(atPath: strayThumb.path), "orphan files removed at launch")
        expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("images/\(it.imageFile!)").path), "referenced image kept")

        try? "{{".write(to: dir.appendingPathComponent("items.json"), atomically: true, encoding: .utf8)
        try? Data([9]).write(to: strayImg)
        _ = ClipboardStore(directory: dir, saveDelay: 0)
        expect(FileManager.default.fileExists(atPath: strayImg.path) && FileManager.default.fileExists(atPath: dir.appendingPathComponent("images/\(it.imageFile!)").path), "nothing is deleted when items.json was corrupt")
    }
    // review #4: the debounced save (now encoded off the main thread) still persists
    do {
        let dir = makeTempDir()
        let s = ClipboardStore(directory: dir, saveDelay: 0.05)
        s.add(.text("debounced"), source: nil)
        RunLoop.main.run(until: Date().addingTimeInterval(0.5))
        s.flush()
        let r = ClipboardStore(directory: dir, saveDelay: 0)
        expect(texts(r) == ["debounced"], "debounced save persisted")
    }
}

func runCorruptBackupTests() {
    let dir = makeTempDir()
    let fm = FileManager.default
    try? Data("broken-1".utf8).write(to: dir.appendingPathComponent("items.json"))
    _ = ClipboardStore(directory: dir, saveDelay: 0)
    try? Data("broken-2".utf8).write(to: dir.appendingPathComponent("items.json"))
    _ = ClipboardStore(directory: dir, saveDelay: 0)
    let bads = ((try? fm.contentsOfDirectory(atPath: dir.path)) ?? []).filter { $0.hasPrefix("items.json.bad") }
    expect(bads.count == 2, "a second corrupt file does not overwrite the first backup (got \(bads))")
}
