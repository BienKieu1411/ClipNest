//
//  ClipboardSettings.swift
//  HappyCopy
//
//  Created by Nguyen Huy Hoang on 3/11/25.
//

import Foundation
import Combine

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

    /// Optional: after picking an item, send ⌘V to the previous app (needs Accessibility).
    @Published var pasteDirectly: Bool {
        didSet { UserDefaults.standard.set(pasteDirectly, forKey: "pasteDirectly") }
    }

    /// Bundle IDs of apps whose copies are never recorded.
    @Published var ignoredApps: [String] {
        didSet { UserDefaults.standard.set(ignoredApps, forKey: "ignoredApps") }
    }

    var ignoredAppSet: Set<String> { Set(ignoredApps) }

    private init() {
        self.ignoredApps = UserDefaults.standard.stringArray(forKey: "ignoredApps") ?? []
        self.pasteDirectly = UserDefaults.standard.bool(forKey: "pasteDirectly")
        if let data = UserDefaults.standard.data(forKey: "hotKey"),
           let saved = try? JSONDecoder().decode(HotKeyCombo.self, from: data), saved.isValid {
            self.hotKey = saved
        } else {
            self.hotKey = .default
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
