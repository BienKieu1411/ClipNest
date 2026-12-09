//
//  HotKeyManager.swift
//  Registers the global shortcut with Carbon; needs no extra permission and works in a sandbox.
//

import Foundation
import Combine
import Carbon.HIToolbox

final class HotKeyManager: ObservableObject {
    static let shared = HotKeyManager()

    /// Called on the main actor when the shortcut is pressed.
    var onTrigger: (() -> Void)?
    /// False when the system refused the combo (for example another app owns it).
    @Published private(set) var isRegistered = false

    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?

    private init() {
        NotificationCenter.default.addObserver(forName: .hotKeyChanged, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.register(AppSettings.shared.hotKey) }
        }
    }

    func register(_ combo: HotKeyCombo) {
        unregister()
        installHandlerIfNeeded()

        let id = EventHotKeyID(signature: OSType(0x434E5354), id: 1)   // 'CNST'
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(combo.keyCode, combo.modifiers, id, GetApplicationEventTarget(), 0, &ref)
        if status == noErr {
            hotKeyRef = ref
            isRegistered = true
        } else {
            hotKeyRef = nil
            isRegistered = false
        }
    }

    private func unregister() {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        hotKeyRef = nil
    }

    private func installHandlerIfNeeded() {
        guard handlerRef == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), hotKeyEventHandler, 1, &spec, nil, &handlerRef)
    }
}

private func hotKeyEventHandler(_ next: EventHandlerCallRef?, _ event: EventRef?, _ userData: UnsafeMutableRawPointer?) -> OSStatus {
    Task { @MainActor in HotKeyManager.shared.onTrigger?() }
    return noErr
}
