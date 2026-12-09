//
//  PasteService.swift
//  Optional "paste directly": re-activate the previous app and send ⌘V. Needs Accessibility.
//

import AppKit
import ApplicationServices

enum PasteService {
    static var isTrusted: Bool { AXIsProcessTrusted() }

    /// No-op without Accessibility permission; the item is already on the pasteboard.
    static func paste(into app: NSRunningApplication?) {
        guard isTrusted else { return }
        app?.activate(options: [])

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            let source = CGEventSource(stateID: .combinedSessionState)
            let vKey: CGKeyCode = 9
            for keyDown in [true, false] {
                let event = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: keyDown)
                event?.flags = .maskCommand
                event?.post(tap: .cgAnnotatedSessionEventTap)
            }
        }
    }
}
