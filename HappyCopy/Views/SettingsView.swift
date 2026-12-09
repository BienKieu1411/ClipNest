//
//  SettingsView.swift
//  HappyCopy
//
//  Created by Nguyen Huy Hoang on 3/11/25.
//

import SwiftUI
import ServiceManagement
import ApplicationServices
import UniformTypeIdentifiers

struct SettingsView: View {
    /// Fits the screen: the sections scroll instead of growing the window past the display.
    private static var windowHeight: CGFloat {
        let available = (NSScreen.main?.visibleFrame.height ?? 800) - 60
        return min(680, max(420, available))
    }

    @ObservedObject var monitor: ClipboardMonitor
    @StateObject private var settings = AppSettings.shared
    @ObservedObject private var hotKeys = HotKeyManager.shared
    @State private var archivePassphrase = ""
    @State private var archiveMessage: String?
    
    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 4) {
                if let appIcon = NSImage(named: NSImage.applicationIconName) {
                        Image(nsImage: appIcon)
                            .resizable()
                            .frame(width: 80, height: 80)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                            .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
                    }
            
                Text(AppInfo.name)
                    .font(.title2)
                    .fontWeight(.semibold)
                    .padding(.horizontal)
            }
            .padding(.top, 20)
            .padding(.bottom, 12)
            
            Divider()
            
            ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                settingsSection(title: "General") {
                    Toggle("Launch at Login", isOn: $settings.launchAtLogin)
                        .onChange(of: settings.launchAtLogin) { _, newValue in
                            setLaunchAtLogin(enabled: newValue)
                        }
                    
                    Toggle("Show Notifications", isOn: $settings.showNotifications)
                }
                .onAppear {
                    settings.launchAtLogin = SMAppService.mainApp.status == .enabled
                }

                settingsSection(title: "Shortcut") {
                    HStack {
                        Text("Open clipboard history")
                        Spacer()
                        HotKeyRecorder(combo: $settings.hotKey)
                    }

                    HStack {
                        Text("Paste next item of the stack")
                        Spacer()
                        HotKeyRecorder(combo: $settings.stackHotKey)
                    }

                    if !hotKeys.isRegistered {
                        Text("Shortcut unavailable: another app may be using it. Choose a different one.")
                            .font(.caption)
                            .foregroundStyle(.red)
                    }

                    Toggle("Paste directly into the previous app", isOn: $settings.pasteDirectly)
                        .onChange(of: settings.pasteDirectly) { _, enabled in
                            if enabled { PasteService.requestAccess() }
                        }

                    Text("Direct paste needs Accessibility permission. Without it, the item is only copied.")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Button("Open Accessibility settings") { openAccessibilitySettings() }
                        .buttonStyle(.link)
                }
                
                Divider()
                
                settingsSection(title: "Storage") {
                    HStack {
                        Text("Maximum Items")
                        Picker("", selection: $settings.maxItems) {
                            Text("50").tag(50)
                            Text("100").tag(100)
                            Text("200").tag(200)
                            Text("500").tag(500)
                            Text("1000").tag(1000)
                            Text("2000").tag(2000)
                        }
                        .frame(width: 100)
                    }

                    Toggle("Clear history when quitting (pinned items stay)", isOn: $settings.clearOnQuit)
                    
                    HStack {
                        Text("Auto-delete after")
                        Picker("", selection: $settings.autoDeleteAfterDays) {
                            Text("1 day").tag(1)
                            Text("3 days").tag(3)
                            Text("7 days").tag(7)
                            Text("30 days").tag(30)
                            Text("Never").tag(0)
                        }
                        .frame(width: 100)
                    }
                }
                
                settingsSection(title: "What to record") {
                    Toggle("Text", isOn: $settings.storeText)
                    Toggle("Links", isOn: $settings.storeURLs)
                    Toggle("Images", isOn: $settings.storeImages)
                    Toggle("Ignore Universal Clipboard (copied on iPhone/iPad)", isOn: $settings.ignoreRemoteClipboard)

                    HStack {
                        Text("Longest text kept")
                        Picker("", selection: $settings.maxTextBytes) {
                            Text("10 KB").tag(10_000)
                            Text("100 KB").tag(100_000)
                            Text("1 MB").tag(1_000_000)
                        }
                        .frame(width: 100)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Never record text matching this pattern (regular expression)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        TextField("e.g. ^sk-[A-Za-z0-9]+", text: $settings.ignoreRegex)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(.body, design: .monospaced))
                        if let error = CaptureRules.regexError(settings.ignoreRegex) {
                            Text("Invalid pattern, ignored: \(error)")
                                .font(.caption)
                                .foregroundStyle(.red)
                        }
                    }
                }

                settingsSection(title: "Apps") {
                    Picker("", selection: $settings.recordOnlyListedApps) {
                        Text("Record everything except these apps").tag(false)
                        Text("Record only these apps").tag(true)
                    }
                    .pickerStyle(.radioGroup)
                    .labelsHidden()

                    if settings.ignoredApps.isEmpty {
                        Text(settings.recordOnlyListedApps
                             ? "The list is empty, so nothing is recorded. Add an app below."
                             : "Copies from listed apps are never recorded.")
                            .font(.caption)
                            .foregroundStyle(settings.recordOnlyListedApps ? .red : .secondary)
                    }

                    ForEach(settings.ignoredApps, id: \.self) { bundleID in
                        HStack {
                            Text(appName(for: bundleID))
                            Spacer()
                            Button {
                                settings.ignoredApps.removeAll { $0 == bundleID }
                            } label: {
                                Image(systemName: "minus.circle")
                            }
                            .buttonStyle(.plain)
                            .help("Remove")
                        }
                    }

                    Menu("Add running app…") {
                        ForEach(addableApps, id: \.bundleIdentifier) { app in
                            Button(app.localizedName ?? app.bundleIdentifier ?? "") {
                                if let id = app.bundleIdentifier { settings.ignoredApps.append(id) }
                            }
                        }
                    }
                    .fixedSize()
                }

                settingsSection(title: "Backup") {
                    SecureField("Passphrase (optional, encrypts the file)", text: $archivePassphrase)
                        .textFieldStyle(.roundedBorder)
                    HStack {
                        Button("Export…") { exportHistory() }
                        Button("Import…") { importHistory() }
                    }
                    if let archiveMessage {
                        Text(archiveMessage).font(.caption).foregroundStyle(.secondary)
                    }
                }

                settingsSection(title: "Clipboard access (macOS)") {
                    Text(accessStatusText)
                        .font(.caption)
                        .foregroundStyle(PasteboardAccess.state == .denied ? .red : .secondary)

                    Button("Open Privacy & Security settings") { PasteboardAccess.openSettings() }
                        .buttonStyle(.link)
                }

                Divider()

                VStack(alignment: .leading, spacing: 16) {
                    Button (action: quitApp) {
                        HStack {
                            Image(systemName: "power")
                            Text("Quit \(AppInfo.name)")
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                    }
                    .buttonStyle(.bordered)
                    .tint(.red)
                    .keyboardShortcut("q", modifiers: .command)
                    
                    Text("Version: \(AppInfo.fullVersion)")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
            .padding()
            }
        }
        .frame(width: 420, height: Self.windowHeight)
        .navigationTitle("")
        .onAppear {
            NSApp.activate(ignoringOtherApps: true)
        }
    }
    
    @ViewBuilder
    private func settingsSection<Content: View>(
        title: LocalizedStringKey,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)
            
            VStack(alignment: .leading, spacing: 12) {
                content()
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(cornerRadius: 12)
        }
    }
    
    private var addableApps: [NSRunningApplication] {
        NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular
                && $0.bundleIdentifier != nil
                && $0.bundleIdentifier != Bundle.main.bundleIdentifier
                && !settings.ignoredApps.contains($0.bundleIdentifier!)
        }
    }

    private func exportHistory() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "ClipNest.clipnest"
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let store = monitor.store
        do {
            let data = try HistoryArchive.export(items: store.items, imageData: { store.imageData(for: $0) },
                                                 passphrase: archivePassphrase)
            try data.write(to: url, options: .atomic)
            archiveMessage = String(localized: "Exported \(store.items.count) items.")
        } catch {
            archiveMessage = String(localized: "Export failed: \(error.localizedDescription)")
        }
    }

    private func importHistory() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let archived = try HistoryArchive.importItems(try Data(contentsOf: url), passphrase: archivePassphrase)
            let before = monitor.store.items.count
            monitor.store.importItems(archived)
            archiveMessage = String(localized: "Imported \(max(0, monitor.store.items.count - before)) new items.")
        } catch HistoryArchive.ArchiveError.passphraseRequired {
            archiveMessage = String(localized: "This file is encrypted. Enter its passphrase first.")
        } catch HistoryArchive.ArchiveError.wrongPassphraseOrCorrupt {
            archiveMessage = String(localized: "Wrong passphrase, or the file is damaged.")
        } catch {
            archiveMessage = String(localized: "This is not a ClipNest backup.")
        }
    }

    private var accessStatusText: LocalizedStringKey {
        switch PasteboardAccess.state {
        case .allowed: return "macOS lets ClipNest read the clipboard."
        case .denied: return "macOS blocks ClipNest from reading the clipboard. Allow it under Privacy & Security → Paste from Other Apps."
        case .ask, .systemDefault: return "macOS may ask before ClipNest reads the clipboard. Choose Allow so copies keep being recorded."
        case .unknown: return "This macOS version does not restrict clipboard reading."
        }
    }

    private func appName(for bundleID: String) -> String {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            return FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
        }
        return bundleID
    }

    private func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    private func quitApp() {
        NSApplication.shared.terminate(nil)
    }
    
    private func setLaunchAtLogin(enabled: Bool) {
        if (SMAppService.mainApp.status == .enabled) == enabled { return }
        if #available(macOS 13.0, *) {
            do {
                if enabled {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
            } catch {
                print(error)
            }
        }
    }
}

// MARK: - Preview
struct SettingsView_Previews: PreviewProvider {
    static var previews: some View {
        SettingsView(monitor: ClipboardMonitor(store: ClipboardStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent("clipnest-preview"))))
            .frame(width: 400)
    }
}
