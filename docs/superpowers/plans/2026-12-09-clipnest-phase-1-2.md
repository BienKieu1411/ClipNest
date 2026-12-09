# ClipNest phase 1 and 2 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (the owner chose native, inline execution for this project). Steps use checkbox syntax.

**Goal:** Add the phase 1 (privacy, recording rules) and phase 2 (productivity) features from the research report to ClipNest, for the owner's personal use.

**Architecture:** Same as the first plan: pure logic in `Services/` and `Models/` with tests in `Tests/` (run by `scripts/test.sh`), thin SwiftUI/AppKit wiring on top.

**Tech Stack:** Swift 5, SwiftUI/AppKit, CryptoKit + CommonCrypto (PBKDF2), Carbon hotkeys. Build with `scripts/build.sh` (no Xcode).

**Spec:** `reports/Tính năng clipboard manager macOS.md` (phases 1 and 2) plus `docs/superpowers/specs/2026-12-09-clipnest-design.md`.

## Global Constraints

- Personal use, no App Store: sandbox stays on, no network, no telemetry, local-only.
- Min macOS 14.6; features that need newer APIs are guarded with `#available`.
- Every user-visible string goes in `Localizable.xcstrings` with English and Vietnamese.
- Pinned items and snippets are never removed by retention rules, "clear last N minutes" or clear-on-quit.
- Commit messages carry no attribution lines.

## Owner decisions and my rulings

| Report item | Ruling |
|---|---|
| Plain-text paste | **Skipped**: ClipNest stores only plain strings, so every paste is already plain text. |
| Paste Stack | Done with a **second global shortcut** (default ⌃⌘V) that pastes the next stacked item into the front app. No key interception, no extra permission beyond direct paste. |
| Search accent folding | Fold case and diacritics, plus `đ`→`d`, for both the stored search text and the query. |
| Snippets | Own file `snippets.json`; placeholders `{date}`, `{time}`, `{datetime}`, `{clipboard}`, `{uuid}`. `{cursor}` is not supported. |
| Export/import | One `.clipnest` JSON file with embedded images; optional passphrase (PBKDF2-SHA256 200k + AES-GCM). Needs the `user-selected.read-write` entitlement. |
| `accessBehavior` | Status row in Settings and a popover banner only when macOS reports `alwaysDeny`; enforcement on macOS 26 is disputed, so no nagging otherwise. |
| Not done | Rich-text storage, iCloud sync, AI/MCP, caret popup, shell-script filters. |

## Review Focus

1. Invalid regex in the ignore rule never crashes or drops everything; it is ignored and flagged in Settings.
2. Allow-list mode with an empty list records nothing, and Settings says so.
3. Import of a wrong passphrase, a truncated file or a foreign JSON fails cleanly and leaves history untouched.
4. Stack with one item, with images only, or emptied while pasting does not crash or loop.
5. "Clear last N minutes" and clear-on-quit keep pinned items.

---

### Task 1: Recording rules (pure logic)
**Files:** Modify `HappyCopy/Services/CaptureFilter.swift`; create `HappyCopy/Models/RecordingPause.swift`, `Tests/CaptureRulesTests.swift`
**Interfaces:**
- Produces: `struct CaptureRules { var ignoredApps: Set<String>; var recordOnlyListedApps: Bool; var ignoreRegex: String; var ignoreRemoteClipboard: Bool; var enabledKinds: Set<ClipboardItemType>; var maxTextBytes: Int }` with `func allows(pasteboardTypes: [String], frontmostBundleID: String?) -> Bool`, `func allows(text: String) -> Bool`, `func allows(kind: ClipboardItemType) -> Bool`, `static func regexError(_ pattern: String) -> String?`.
- Produces: `struct RecordingPause { var until: Date?; var ignoreNext: Bool; func isPaused(now: Date) -> Bool; mutating func consumeIfSkipping(now: Date) -> Bool }` (`until == .distantFuture` means until resumed).
- [ ] Tests: concealed/transient/auto-generated still ignored; `com.apple.is-remote-clipboard` ignored only when enabled; allow-list ignores everything not listed and everything when the list is empty; invalid regex `"("` matches nothing and `regexError` is non-nil; valid regex `"^sk-[A-Za-z0-9]+"` blocks `"sk-abc"`; disabled kinds blocked; text over `maxTextBytes` blocked; pause: `until` in the future skips, past does not, `ignoreNext` skips exactly once.
- [ ] Run `scripts/test.sh` (RED), implement, run (GREEN), commit.

### Task 2: Store additions and search folding
**Files:** Modify `ClipboardStore.swift`, `ClipboardItem.swift`; create `HappyCopy/Helpers/SearchFolding.swift`, `Tests/SearchFoldingTests.swift`
**Interfaces:**
- Produces: `enum SearchFolding { static func fold(_ s: String) -> String }`; `ClipboardStore.deleteUnpinned(since: Date)`; `searchText` now stores `SearchFolding.fold(...)`.
- [ ] Tests: `fold("Đăng Nhập") == "dang nhap"`; NFC and NFD spellings of "Việt" fold equal; `deleteUnpinned(since:)` removes unpinned items newer than the date, keeps older and pinned (Review Focus 5); existing store tests still pass.
- [ ] RED, implement, GREEN, commit.

### Task 3: Phase 1 wiring (monitor, settings, UI)
**Files:** Modify `ClipboardSettings.swift`, `ClipboardMonitor.swift`, `AppDelegate.swift`, `SettingsView.swift`, `ContentView.swift`, `PasteService.swift`
- [ ] `AppSettings` gains: `recordOnlyListedApps`, `ignoreRegex`, `ignoreRemoteClipboard` (default false), `storeText/storeURLs/storeImages` (default true), `maxTextBytes` (default 1_000_000; choices 10 KB, 100 KB, 1 MB), `clearOnQuit` (default false); `ignoredApps` row text changes in allow-list mode; computed `captureRules: CaptureRules`.
- [ ] Monitor: use `captureRules` and `RecordingPause`; `@Published var pause`; `pauseFor(minutes:)`, `pauseUntilResumed()`, `resume()`, `ignoreNextCopy()`; `clearLast(minutes:)` calls `deleteUnpinned(since:)`.
- [ ] UI: header pause menu (Pause 5/30/60 min, until resumed, Ignore next copy, Clear last 5/15/60 min); menu-bar icon switches to a paused symbol while paused; Settings: rules section (allow-list toggle with empty-list warning, regex field with error text, kinds toggles, Universal Clipboard toggle, max text size), clear-on-quit toggle, max items adds 1000 and 2000, "Clipboard access (macOS)" status row from `NSPasteboard.general.accessBehavior` (guarded `#available(macOS 15.4, *)`), popover banner when `.alwaysDeny`.
- [ ] `AppDelegate.applicationWillTerminate`: `clearUnpinned()` when `clearOnQuit`, then flush.
- [ ] `PasteService.isTrusted` becomes `AXIsProcessTrusted() || CGPreflightPostEventAccess()`; request uses both.
- [ ] Build, run, check items.json after: paused copy not recorded, ignore-next skips exactly one, disabled kind not recorded. Commit.

### Task 4: Text transforms
**Files:** Create `HappyCopy/Helpers/TextTransform.swift`, `Tests/TextTransformTests.swift`; modify `ClipboardRow.swift`, `ClipboardMonitor.swift`
**Interfaces:**
- Produces: `enum TextTransform: CaseIterable { case trim, uppercase, lowercase, titleCase, removeLineBreaks, sortLines, uniqueLines, jsonPretty, jsonMinify, urlEncode, urlDecode, base64Encode, base64Decode, stripTracking }` with `func apply(_ s: String) -> String?` (nil when not applicable, e.g. invalid JSON) and `var title: LocalizedStringKey`. `ClipboardMonitor.applyTransform(_:to:)` adds the result as a new item and copies it.
- [ ] Tests with exact values: `trim("  a b \n") == "a b"`; `jsonPretty("{\"b\":1,\"a\":2}")` is valid JSON with keys sorted and indented, `jsonPretty("{")` is nil; `stripTracking("https://a.com/p?utm_source=x&id=7&fbclid=Z#h") == "https://a.com/p?id=7#h"`, and a URL with only tracking params loses the `?`; `base64Decode("not base64!")` is nil; `uniqueLines("a\nb\na") == "a\nb"`.
- [ ] RED, implement, GREEN; row context menu "Transform" lists applicable transforms; commit.

### Task 5: Snippets
**Files:** Create `HappyCopy/Models/Snippet.swift`, `HappyCopy/Services/SnippetStore.swift`, `HappyCopy/Views/SnippetsView.swift`, `Tests/SnippetTests.swift`; modify `ContentView.swift`, `AppDelegate.swift`
**Interfaces:**
- Produces: `struct Snippet: Identifiable, Codable, Equatable { id: UUID; title: String; body: String }` with `func expanded(now: Date, clipboard: String?, uuid: UUID) -> String`; `final class SnippetStore: ObservableObject { @Published private(set) var snippets: [Snippet]; init(directory: URL); func add(title:body:) -> Snippet; func update(_:); func delete(_ id: UUID); func flush() }`.
- [ ] Tests: `{date}` → `yyyy-MM-dd`, `{time}` → `HH:mm`, `{datetime}`, `{clipboard}` → current text or empty string, `{uuid}`, unknown `{foo}` left as is; store persists across instances; corrupt `snippets.json` starts empty and is kept as `.bad`.
- [ ] RED, implement, GREEN. UI: segmented control History | Snippets in the popover; Snippets tab lists snippets, Return/click copies the expanded text (and pastes if direct paste is on) without adding to history; add/edit/delete via an inline form. Commit.

### Task 6: Multi-select and source-app filter
**Files:** Create `HappyCopy/Helpers/JoinSeparator.swift`, `Tests/JoinTests.swift`; modify `ContentView.swift`, `ClipboardRow.swift`, `ClipboardMonitor.swift`
**Interfaces:**
- Produces: `enum JoinSeparator: CaseIterable { case newline, space, comma, none }` with `var value: String`; `ClipboardMonitor.copyJoined(_ items: [ClipboardItem], separator: JoinSeparator) -> Bool` (text and URL items only, in list order, images skipped; false when nothing to join).
- [ ] Tests: joining `["a","b","c"]` with each separator gives `"a\nb\nc"`, `"a b c"`, `"a, b, c"`, `"abc"`; images-only selection returns false and leaves the pasteboard alone.
- [ ] UI: ⌘S toggles selection on the highlighted item, a checkmark button on hover; a bottom bar shows count, separator picker, Copy joined, Start stack (Task 7), Clear; source-app filter menu next to the type filter (distinct `sourceAppName`s). Commit.

### Task 7: Paste Stack
**Files:** Modify `HotKeyManager.swift`, `ClipboardSettings.swift`, `SettingsView.swift`, `AppDelegate.swift`, `ClipboardMonitor.swift`; create `HappyCopy/Models/PasteStack.swift`, `Tests/PasteStackTests.swift`
**Interfaces:**
- Produces: `struct PasteStack { private(set) var ids: [UUID]; private(set) var position: Int; init(ids: [UUID]); var remaining: Int; var isFinished: Bool; mutating func next() -> UUID? }`.
- Produces: `HotKeyManager.register(_ combo: HotKeyCombo, slot: HotKeySlot)` where `enum HotKeySlot: UInt32 { case popover = 1, pasteStack = 2 }` and `var onTrigger: [HotKeySlot: () -> Void]`; `AppSettings.stackHotKey` (default ⌃⌘V).
- [ ] Tests: stack of 3 yields ids in order then nil and `isFinished`; stack of 0 or 1 does not crash; ids deleted from history mid-stack are skipped by the caller (Review Focus 4).
- [ ] Wire: Start stack from the selection bar closes the popover; the stack hotkey copies the next item without bumping, then `PasteService.paste(into: nil)`; the status item title shows `remaining`; the stack ends and clears the title when finished or when stopped from the popover; with direct paste off the hotkey only copies the next item.
- [ ] Commit.

### Task 8: Export / import
**Files:** Create `HappyCopy/Services/HistoryArchive.swift`, `Tests/HistoryArchiveTests.swift`; modify `ClipboardStore.swift`, `SettingsView.swift`, `scripts/ClipNest.entitlements`, `project.pbxproj` (`ENABLE_USER_SELECTED_FILES = readwrite`)
**Interfaces:**
- Produces: `enum HistoryArchive { static func export(items: [ClipboardItem], imageData: (ClipboardItem) -> Data?, passphrase: String?) throws -> Data; static func importItems(_ data: Data, passphrase: String?) throws -> [ArchivedItem]; enum ArchiveError: Error { case wrongPassphraseOrCorrupt, notAnArchive, passphraseRequired } }`, `struct ArchivedItem { var item: ClipboardItem; var imageData: Data? }`; `ClipboardStore.importItems(_ archived: [ArchivedItem])` merges by `contentHash` (existing kept).
- [ ] Tests: round trip with and without passphrase (text, URL, image, pin flag preserved); wrong passphrase → `.wrongPassphraseOrCorrupt`; encrypted file without passphrase → `.passphraseRequired`; truncated bytes and `{"a":1}` → `.notAnArchive` or `.wrongPassphraseOrCorrupt`; importing twice does not duplicate (Review Focus 3).
- [ ] Settings: Export… and Import… buttons with an optional passphrase field; both report success or the error text. Commit.

### Task 9: Strings, docs, final verification
- [ ] Add every new string to `Localizable.xcstrings` (vi); update README feature list and shortcuts; `scripts/test.sh` all green; `scripts/build.sh` ok; offscreen-render the new views; final whole-branch review as before (fix Critical/Important in one pass, ledger the minors).
