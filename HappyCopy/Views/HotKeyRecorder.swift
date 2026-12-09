//
//  HotKeyRecorder.swift
//  Click, then press a shortcut; Esc cancels.
//

import SwiftUI
import AppKit

struct HotKeyRecorder: View {
    @Binding var combo: HotKeyCombo
    @State private var recording = false
    @State private var monitor: Any?

    var body: some View {
        Button(recording ? String(localized: "Press shortcut…") : combo.displayString) {
            recording ? stop() : start()
        }
        .buttonStyle(.bordered)
        .frame(minWidth: 130)
        .onDisappear { stop() }
    }

    private func start() {
        recording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 {   // Esc
                stop()
                return nil
            }
            let candidate = HotKeyCombo(keyCode: UInt32(event.keyCode), modifiers: Self.carbon(event.modifierFlags))
            if candidate.isValid {
                combo = candidate
                stop()
            } else {
                NSSound.beep()
            }
            return nil
        }
    }

    private func stop() {
        recording = false
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }

    private static func carbon(_ flags: NSEvent.ModifierFlags) -> UInt32 {
        var m: UInt32 = 0
        if flags.contains(.command) { m |= HotKeyCombo.command }
        if flags.contains(.shift) { m |= HotKeyCombo.shift }
        if flags.contains(.option) { m |= HotKeyCombo.option }
        if flags.contains(.control) { m |= HotKeyCombo.control }
        return m
    }
}
