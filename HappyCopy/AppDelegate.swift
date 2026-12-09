//
//  AppDelegate.swift
//  HappyCopy
//
//  Created by Nguyen Huy Hoang on 3/11/25.
//

import SwiftUI
import AppKit
import UserNotifications
import Combine

class AppDelegate: NSObject, NSApplicationDelegate {
    var statusItem: NSStatusItem?
    private var cancellables = Set<AnyCancellable>()
    var popover = NSPopover()
    /// The app that was frontmost before the popover opened (target of direct paste).
    var previousApp: NSRunningApplication?
    lazy var snippetStore: SnippetStore = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return SnippetStore(directory: base.appendingPathComponent("ClipNest", isDirectory: true))
    }()
    lazy var monitor: ClipboardMonitor = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let store = ClipboardStore(directory: base.appendingPathComponent("ClipNest", isDirectory: true))
        return ClipboardMonitor(store: store)
    }()
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Request notification permission
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, error in
            if granted {
                return
            } else {
                return
            }
        }
        
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        
        if let button = statusItem?.button {
            button.image = NSImage(systemSymbolName: "sparkle.text.clipboard.fill", accessibilityDescription: AppInfo.name)
            button.action = #selector(togglePopover)
        }
        
        popover.contentSize = NSSize(width: 350, height: 500)
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(rootView: ContentView(
            monitor: monitor,
            snippets: snippetStore,
            onChosen: { [weak self] in
                guard let self else { return }
                self.popover.performClose(nil)
                if AppSettings.shared.pasteDirectly { PasteService.paste(into: self.previousApp) }
            },
            onClose: { [weak self] in self?.popover.performClose(nil) }
        ))
        
        monitor.startMonitoring()

        // Paused recording shows a different menu-bar icon.
        monitor.$stack
            .receive(on: DispatchQueue.main)
            .sink { [weak self] stack in
                self?.statusItem?.button?.title = stack.map { " \($0.remaining)" } ?? ""
            }
            .store(in: &cancellables)

        monitor.$isPaused
            .receive(on: DispatchQueue.main)
            .sink { [weak self] paused in
                let name = paused ? "pause.circle.fill" : "sparkle.text.clipboard.fill"
                self?.statusItem?.button?.image = NSImage(systemSymbolName: name, accessibilityDescription: AppInfo.name)
            }
            .store(in: &cancellables)

        HotKeyManager.shared.onTrigger[.popover] = { [weak self] in self?.togglePopover() }
        HotKeyManager.shared.onTrigger[.pasteStack] = { [weak self] in
            guard let self, self.monitor.copyNextFromStack() else { return }
            if AppSettings.shared.pasteDirectly { PasteService.paste(into: nil) }
        }
        HotKeyManager.shared.register(AppSettings.shared.hotKey, slot: .popover)
        HotKeyManager.shared.register(AppSettings.shared.stackHotKey, slot: .pasteStack)
        
        NSApp.setActivationPolicy(.accessory)
    }
    
    func applicationWillTerminate(_ notification: Notification) {
        if AppSettings.shared.clearOnQuit { monitor.store.clearUnpinned() }
        monitor.store.flush()
        snippetStore.flush()
    }

    @objc func togglePopover() {
        guard let button = statusItem?.button else { return }
        
        if popover.isShown {
            popover.performClose(nil)
        } else {
            let front = NSWorkspace.shared.frontmostApplication
            previousApp = front?.bundleIdentifier == Bundle.main.bundleIdentifier ? nil : front
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            
            DispatchQueue.main.async {
                NSApp.activate(ignoringOtherApps: true)
                self.popover.contentViewController?.view.window?.makeKey()
                NotificationCenter.default.post(name: .popoverDidShow, object: nil)
            }
        }
    }
}
