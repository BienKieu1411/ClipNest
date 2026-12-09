import Foundation

func runHistoryArchiveTests() {
    let src = ClipboardStore(directory: makeTempDir(), saveDelay: 0)
    src.add(.text("hello"), source: SourceApp(name: "Notes", bundleID: "com.apple.Notes"))
    src.add(.url("https://example.com"), source: nil)
    let png = Data([0x89, 0x50, 0x4E, 0x47, 1, 2, 3])
    src.add(.image(png, format: "png", compressed: false, width: 2, height: 3), source: nil)
    let pinned = src.items.first { $0.text == "hello" }!
    src.togglePin(pinned.id)

    func archive(_ pass: String?) throws -> Data {
        try HistoryArchive.export(items: src.items, imageData: { src.imageData(for: $0) }, passphrase: pass)
    }

    for pass in [nil, "s3cret"] as [String?] {
        let label = pass == nil ? "plain" : "encrypted"
        do {
            let data = try archive(pass)
            let back = try HistoryArchive.importItems(data, passphrase: pass)
            expect(back.count == 3, "\(label): 3 items")
            expect(back.contains { $0.item.text == "hello" && $0.item.pinned && $0.item.sourceAppName == "Notes" }, "\(label): text, pin and source kept")
            expect(back.contains { $0.item.type == .url }, "\(label): url kept")
            expect(back.contains { $0.item.type == .image && $0.imageData == png }, "\(label): image bytes kept")
        } catch { expect(false, "\(label) round trip threw \(error)") }
    }

    // Review Focus 3: bad inputs fail cleanly
    do {
        let enc = try archive("right")
        do { _ = try HistoryArchive.importItems(enc, passphrase: "wrong"); expect(false, "wrong passphrase must throw") }
        catch HistoryArchive.ArchiveError.wrongPassphraseOrCorrupt { expect(true, "wrong passphrase") }
        catch { expect(false, "wrong passphrase threw \(error)") }
        do { _ = try HistoryArchive.importItems(enc, passphrase: nil); expect(false, "missing passphrase must throw") }
        catch HistoryArchive.ArchiveError.passphraseRequired { expect(true, "passphrase required") }
        catch { expect(false, "missing passphrase threw \(error)") }
        do { _ = try HistoryArchive.importItems(enc.prefix(40), passphrase: "right"); expect(false, "truncated must throw") }
        catch { expect(true, "truncated encrypted file throws") }
    } catch { expect(false, "setup threw \(error)") }
    do { _ = try HistoryArchive.importItems(Data("{\"a\":1}".utf8), passphrase: nil); expect(false, "foreign json must throw") }
    catch HistoryArchive.ArchiveError.notAnArchive { expect(true, "foreign json") }
    catch { expect(false, "foreign json threw \(error)") }
    do { _ = try HistoryArchive.importItems(Data("garbage".utf8), passphrase: nil); expect(false, "garbage must throw") }
    catch { expect(true, "garbage throws") }

    // Import merges and never duplicates; failed import leaves history untouched
    let dst = ClipboardStore(directory: makeTempDir(), saveDelay: 0)
    dst.add(.text("hello"), source: nil)
    let archived = (try? HistoryArchive.importItems(try archive(nil), passphrase: nil)) ?? []
    dst.importItems(archived)
    dst.importItems(archived)
    expect(dst.items.count == 3, "import merges by hash, twice adds nothing (got \(dst.items.count))")
    expect(dst.items.filter { $0.text == "hello" }.count == 1, "existing item kept once")
}
