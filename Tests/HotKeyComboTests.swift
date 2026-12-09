import Foundation

func runHotKeyComboTests() {
    expect(HotKeyCombo.default.displayString == "⇧⌘V", "default shows ⇧⌘V (got \(HotKeyCombo.default.displayString))")
    expect(HotKeyCombo(keyCode: 49, modifiers: HotKeyCombo.option | HotKeyCombo.command).displayString == "⌥⌘Space", "option+cmd+space")
    expect(HotKeyCombo(keyCode: 122, modifiers: HotKeyCombo.control).displayString == "⌃F1", "control+F1")
    expect(HotKeyCombo.default.isValid, "default is valid")
    expect(!HotKeyCombo(keyCode: 9, modifiers: HotKeyCombo.shift).isValid, "shift alone is not enough")
    expect(!HotKeyCombo(keyCode: 9, modifiers: 0).isValid, "no modifier is invalid")

    let data = try? JSONEncoder().encode(HotKeyCombo.default)
    let back = data.flatMap { try? JSONDecoder().decode(HotKeyCombo.self, from: $0) }
    expect(back == HotKeyCombo.default, "codable round-trip")
}
