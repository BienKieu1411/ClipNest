//
//  HotKeyManager.swift
//  Registers the global shortcut with Carbon; needs no extra permission and works in a sandbox.
//

import Foundation
import Combine
import Carbon.HIToolbox

enum HotKeySlot: UInt32 { case popover = 1, pasteStack = 2 }

final class HotKeyManager: ObservableObject {
    static let shared = HotKeyManager()

    /// Called on the main actor when the shortcut is pressed.
    var onTrigger: [HotKeySlot: () -> Void] = [:]
    /// False when the system refused the popover combo (for example another app owns it).
    @Published private(set) var isRegistered = false

    private var hotKeyRefs: [HotKeySlot: EventHotKeyRef] = [:]
    private var handlerRef: EventHandlerRef?

    private init() {
        NotificationCenter.default.addObserver(forName: .hotKeyChanged, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { 
                self?.register(AppSettings.shared.hotKey, slot: .popover)
                self?.register(AppSettings.shared.stackHotKey, slot: .pasteStack)
            }
        }
    }

    func register(_ combo: HotKeyCombo, slot: HotKeySlot = .popover) {
        unregister(slot)
        installHandlerIfNeeded()

        let id = EventHotKeyID(signature: OSType(0x434E5354), id: slot.rawValue)   // 'CNST'
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(combo.keyCode, combo.modifiers, id, GetApplicationEventTarget(), 0, &ref)
        if status == noErr, let ref { hotKeyRefs[slot] = ref }
        if slot == .popover { isRegistered = status == noErr }
    }

    private func unregister(_ slot: HotKeySlot) {
        if let ref = hotKeyRefs[slot] { UnregisterEventHotKey(ref) }
        hotKeyRefs[slot] = nil
    }

    fileprivate func fire(_ id: UInt32) {
        if let slot = HotKeySlot(rawValue: id) { onTrigger[slot]?() }
    }

    private func installHandlerIfNeeded() {
        guard handlerRef == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), hotKeyEventHandler, 1, &spec, nil, &handlerRef)
    }
}

private func hotKeyEventHandler(_ next: EventHandlerCallRef?, _ event: EventRef?, _ userData: UnsafeMutableRawPointer?) -> OSStatus {
    var hk = EventHotKeyID()
    GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                      MemoryLayout<EventHotKeyID>.size, nil, &hk)
    let id = hk.id
    Task { @MainActor in HotKeyManager.shared.fire(id) }
    return noErr
}
