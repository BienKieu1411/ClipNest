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

    private var panel: ClipPanel?
    private var panelHost: NSHostingView<AnyView>?
    private var panelBackdrop: NSView?
    private var settingsWindow: NSWindow?
    private var settingsBackdrop: NSView?
    /// When the panel last closed because it lost focus; stops the menu-bar click that caused it from reopening it.
    private var lastAutoHide = Date.distantPast

    /// The app that was frontmost before the panel opened (target of direct paste).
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
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem?.button {
            button.image = MenuBarIcon.image(paused: false)
            button.action = #selector(togglePopover)
        }

        setupPanel()
        monitor.startMonitoring()

        monitor.$stack
            .receive(on: DispatchQueue.main)
            .sink { [weak self] stack in
                self?.statusItem?.button?.title = stack.map { " \($0.remaining)" } ?? ""
            }
            .store(in: &cancellables)

        // Paused recording shows a different menu-bar icon.
        monitor.$isPaused
            .receive(on: DispatchQueue.main)
            .sink { [weak self] paused in
                self?.statusItem?.button?.image = MenuBarIcon.image(paused: paused)
            }
            .store(in: &cancellables)

        // The transparency slider in Settings updates both glass backdrops live.
        AppSettings.shared.$panelOpacity
            .receive(on: DispatchQueue.main)
            .sink { [weak self] value in
                self?.panelBackdrop?.alphaValue = value
                self?.settingsBackdrop?.alphaValue = value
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

    // MARK: - History panel

    private func setupPanel() {
        let host = NSHostingView(rootView: AnyView(EmptyView()))
        host.sizingOptions = []
        let chrome = PanelChrome.make(content: host, cornerRadius: 22)
        chrome.backdrop.alphaValue = AppSettings.shared.panelOpacity

        let panel = ClipPanel()
        panel.contentView = chrome.root
        panel.onResign = { [weak self] in
            self?.lastAutoHide = Date()
            self?.hidePanel()
        }
        self.panel = panel
        panelHost = host
        panelBackdrop = chrome.backdrop
    }

    private func makeContent() -> AnyView {
        AnyView(ContentView(
            monitor: monitor,
            snippets: snippetStore,
            onChosen: { [weak self] in
                guard let self else { return }
                self.hidePanel()
                if AppSettings.shared.pasteDirectly { PasteService.paste(into: self.previousApp) }
            },
            onClose: { [weak self] in self?.hidePanel() },
            onOpenSettings: { [weak self] in
                self?.hidePanel()
                self?.openSettings()
            }
        ))
    }

    @objc func togglePopover() {
        if let panel, panel.isVisible {
            hidePanel()
        } else if Date().timeIntervalSince(lastAutoHide) > 0.25 {
            showPanel()
        }
    }

    private func showPanel() {
        guard let panel, let host = panelHost else { return }
        let front = NSWorkspace.shared.frontmostApplication
        previousApp = front?.bundleIdentifier == Bundle.main.bundleIdentifier ? nil : front

        host.rootView = makeContent()
        panel.place(below: statusItem?.button?.window?.frame)
        panel.alphaValue = 0
        panel.makeKeyAndOrderFront(nil)
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.12
            panel.animator().alphaValue = 1
        }
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: .popoverDidShow, object: nil)
        }
    }

    private func hidePanel() {
        guard let panel, panel.isVisible else { return }
        panel.orderOut(nil)
        // Drop the SwiftUI tree while hidden: no re-rendering on every clipboard change, less memory.
        panelHost?.rootView = AnyView(EmptyView())
    }

    // MARK: - Settings window

    func openSettings() {
        if settingsWindow == nil {
            let host = NSHostingView(rootView: SettingsView(monitor: monitor))
            host.sizingOptions = []
            let chrome = PanelChrome.make(content: host, cornerRadius: 0)
            chrome.backdrop.alphaValue = AppSettings.shared.panelOpacity

            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 760, height: 560),
                                  styleMask: [.titled, .closable, .fullSizeContentView],
                                  backing: .buffered, defer: false)
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.isOpaque = false
            window.backgroundColor = .clear
            window.isReleasedWhenClosed = false
            window.contentView = chrome.root
            settingsWindow = window
            settingsBackdrop = chrome.backdrop
        }
        settingsWindow?.center()
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }
}
