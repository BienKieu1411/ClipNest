//
//  ClipboardSettings.swift
//  HappyCopy
//
//  Created by Nguyen Huy Hoang on 3/11/25.
//

import Foundation
import Combine
import Carbon.HIToolbox

class AppSettings: ObservableObject {
    static let shared = AppSettings()
    
    @Published var launchAtLogin: Bool {
        didSet { UserDefaults.standard.set(launchAtLogin, forKey: "launchAtLogin")}
    }
    
    @Published var maxItems: Int {
        didSet { UserDefaults.standard.set(maxItems, forKey: "maxItems") }
    }
    
    @Published var autoDeleteAfterDays: Int {
        didSet { UserDefaults.standard.set(autoDeleteAfterDays, forKey: "autoDeleteAfterDays")}
    }
    
    @Published var showNotifications: Bool {
        didSet {
            UserDefaults.standard.set(showNotifications, forKey: "showNotifications")
        }
    }
    
    @Published var hotKey: HotKeyCombo {
        didSet {
            if let data = try? JSONEncoder().encode(hotKey) { UserDefaults.standard.set(data, forKey: "hotKey") }
            NotificationCenter.default.post(name: .hotKeyChanged, object: nil)
        }
    }

    /// Pastes the next item of the Paste Stack.
    @Published var stackHotKey: HotKeyCombo {
        didSet {
            if let data = try? JSONEncoder().encode(stackHotKey) { UserDefaults.standard.set(data, forKey: "stackHotKey") }
            NotificationCenter.default.post(name: .hotKeyChanged, object: nil)
        }
    }

    /// Optional: after picking an item, send ⌘V to the previous app (needs Accessibility).
    @Published var pasteDirectly: Bool {
        didSet { UserDefaults.standard.set(pasteDirectly, forKey: "pasteDirectly") }
    }

    /// Bundle IDs of apps whose copies are never recorded.
    @Published var ignoredApps: [String] {
        didSet { UserDefaults.standard.set(ignoredApps, forKey: "ignoredApps") }
    }

    var ignoredAppSet: Set<String> { Set(ignoredApps) }

    /// When true, `ignoredApps` is an allow-list.
    @Published var recordOnlyListedApps: Bool {
        didSet { UserDefaults.standard.set(recordOnlyListedApps, forKey: "recordOnlyListedApps") }
    }

    /// Text matching this regular expression is never recorded.
    @Published var ignoreRegex: String {
        didSet { UserDefaults.standard.set(ignoreRegex, forKey: "ignoreRegex") }
    }

    @Published var ignoreRemoteClipboard: Bool {
        didSet { UserDefaults.standard.set(ignoreRemoteClipboard, forKey: "ignoreRemoteClipboard") }
    }

    @Published var storeText: Bool {
        didSet { UserDefaults.standard.set(storeText, forKey: "storeText") }
    }

    @Published var storeURLs: Bool {
        didSet { UserDefaults.standard.set(storeURLs, forKey: "storeURLs") }
    }

    @Published var storeImages: Bool {
        didSet { UserDefaults.standard.set(storeImages, forKey: "storeImages") }
    }

    /// Longest text (in bytes) that is kept.
    @Published var maxTextBytes: Int {
        didSet { UserDefaults.standard.set(maxTextBytes, forKey: "maxTextBytes") }
    }

    @Published var clearOnQuit: Bool {
        didSet { UserDefaults.standard.set(clearOnQuit, forKey: "clearOnQuit") }
    }

    /// Opacity of the glass behind the history panel and Settings (lower = more see-through).
    @Published var panelOpacity: Double {
        didSet { UserDefaults.standard.set(panelOpacity, forKey: "panelOpacity") }
    }

    static let panelOpacityRange: ClosedRange<Double> = 0.3...1.0

    var captureRules: CaptureRules {
        var kinds = Set<ClipboardItemType>()
        if storeText { kinds.insert(.text) }
        if storeURLs { kinds.insert(.url) }
        if storeImages { kinds.insert(.image) }
        return CaptureRules(ignoredApps: ignoredAppSet, recordOnlyListedApps: recordOnlyListedApps,
                            ignoreRegex: ignoreRegex, ignoreRemoteClipboard: ignoreRemoteClipboard,
                            enabledKinds: kinds, maxTextBytes: maxTextBytes)
    }

    private init() {
        let d = UserDefaults.standard
        self.ignoredApps = d.stringArray(forKey: "ignoredApps") ?? []
        self.recordOnlyListedApps = d.bool(forKey: "recordOnlyListedApps")
        self.ignoreRegex = d.string(forKey: "ignoreRegex") ?? ""
        self.ignoreRemoteClipboard = d.bool(forKey: "ignoreRemoteClipboard")
        self.storeText = d.object(forKey: "storeText") as? Bool ?? true
        self.storeURLs = d.object(forKey: "storeURLs") as? Bool ?? true
        self.storeImages = d.object(forKey: "storeImages") as? Bool ?? true
        self.maxTextBytes = d.object(forKey: "maxTextBytes") as? Int ?? CaptureFilter.maxTextBytes
        self.clearOnQuit = d.bool(forKey: "clearOnQuit")
        let savedOpacity = d.object(forKey: "panelOpacity") as? Double ?? 0.92
        self.panelOpacity = min(max(savedOpacity, Self.panelOpacityRange.lowerBound), Self.panelOpacityRange.upperBound)
        self.pasteDirectly = UserDefaults.standard.bool(forKey: "pasteDirectly")
        if let data = UserDefaults.standard.data(forKey: "hotKey"),
           let saved = try? JSONDecoder().decode(HotKeyCombo.self, from: data), saved.isValid {
            self.hotKey = saved
        } else {
            self.hotKey = .default
        }
        if let data = UserDefaults.standard.data(forKey: "stackHotKey"),
           let saved = try? JSONDecoder().decode(HotKeyCombo.self, from: data), saved.isValid {
            self.stackHotKey = saved
        } else {
            self.stackHotKey = HotKeyCombo(keyCode: 9, modifiers: UInt32(controlKey | cmdKey))
        }
        self.launchAtLogin = UserDefaults.standard.bool(forKey: "launchAtLogin")
        
        if let savedMaxItems = UserDefaults.standard.object(forKey: "maxItems") as? Int {
            self.maxItems = savedMaxItems
        } else {
            self.maxItems = 100
        }
    
        if let savedAutoDelete = UserDefaults.standard.object(forKey: "autoDeleteAfterDays") as? Int {
            self.autoDeleteAfterDays = savedAutoDelete
        } else {
            self.autoDeleteAfterDays = 7
        }
        
        self.showNotifications = UserDefaults.standard.bool(forKey: "showNotifications")
    }
}

extension Notification.Name {
    static let hotKeyChanged = Notification.Name("hotKeyChanged")
}
