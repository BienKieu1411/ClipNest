import Foundation

func runSearchFoldingTests() {
    expect(SearchFolding.fold("Đăng Nhập") == "dang nhap", "vietnamese folds to ascii (got \(SearchFolding.fold("Đăng Nhập")))")
    expect(SearchFolding.fold("đường") == "duong", "lowercase đ")
    let nfc = "Vi\u{1EC7}t"                 // ệ precomposed
    let nfd = "Vie\u{0323}\u{0302}t"        // e + dot below + circumflex
    expect(SearchFolding.fold(nfc) == "viet" && SearchFolding.fold(nfd) == "viet", "NFC and NFD fold equal")
    expect(SearchFolding.fold("Hello WORLD") == "hello world", "case folds")
    expect(SearchFolding.fold("") == "", "empty stays empty")

    let s = ClipboardStore(directory: makeTempDir(), saveDelay: 0)
    s.add(.text("Đăng nhập tài khoản"), source: nil)
    expect(s.items[0].searchText.contains(SearchFolding.fold("dang nhap")), "stored search text is folded")

    // deleteUnpinned(since:) (Review Focus 5)
    let t = ClipboardStore(directory: makeTempDir(), saveDelay: 0)
    t.add(.text("old"), source: nil)
    let cut = Date().addingTimeInterval(0.2)
    RunLoop.current.run(until: Date().addingTimeInterval(0.4))
    t.add(.text("new1"), source: nil)
    let pinned = t.add(.text("new-pinned"), source: nil)
    t.togglePin(pinned.id)
    t.deleteUnpinned(since: cut)
    expect(t.items.map { $0.text ?? "" } == ["new-pinned", "old"], "deleteUnpinned(since:) keeps older and pinned (got \(t.items.map { $0.text ?? "" }))")
}
