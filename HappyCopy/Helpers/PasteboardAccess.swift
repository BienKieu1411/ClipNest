//
//  PasteboardAccess.swift
//  macOS 15.4+ can ask before apps read the clipboard programmatically ("Paste from Other Apps").
//

import AppKit

enum PasteboardAccess {
    enum State { case allowed, ask, denied, systemDefault, unknown }

    static var state: State {
        if #available(macOS 15.4, *) {
            switch NSPasteboard.general.accessBehavior {
            case .alwaysAllow: return .allowed
            case .alwaysDeny: return .denied
            case .ask: return .ask
            case .default: return .systemDefault
            @unknown default: return .unknown
            }
        }
        return .unknown
    }

    /// Apple deliberately offers no deep link to the pane, so open Privacy & Security.
    static func openSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security") {
            NSWorkspace.shared.open(url)
        }
    }
}
