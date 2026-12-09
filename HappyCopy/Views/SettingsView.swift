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
    enum Tab: String, CaseIterable, Identifiable {
        case general, shortcuts, recording, storage, about
        var id: Self { self }

        var title: LocalizedStringKey {
            switch self {
            case .general: return "General"
            case .shortcuts: return "Shortcuts"
            case .recording: return "Recording"
            case .storage: return "Storage"
            case .about: return "About"
            }
        }

        var icon: String {
            switch self {
            case .general: return "slider.horizontal.3"
            case .shortcuts: return "command"
            case .recording: return "record.circle"
            case .storage: return "externaldrive"
            case .about: return "info.circle"
            }
        }
    }

    @ObservedObject var monitor: ClipboardMonitor
    @ObservedObject private var settings = AppSettings.shared
    @ObservedObject private var hotKeys = HotKeyManager.shared
    @State private var tab: Tab = .general
    @State private var archivePassphrase = ""
    @State private var archiveMessage: String?

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider().opacity(0.4)
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(tab.title)
                        .font(.title.weight(.semibold))
                    detail
                }
                .padding(.horizontal, 24)
                .padding(.top, 34)
                .padding(.bottom, 24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(width: 760, height: 560)
        .onAppear {
            settings.launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 10) {
                if let appIcon = NSImage(named: NSImage.applicationIconName) {
                    Image(nsImage: appIcon).resizable().frame(width: 36, height: 36)
                }
                Text(AppInfo.name).font(.headline)
            }
            .padding(.bottom, 14)

            GlassGroup(spacing: 6) {
                VStack(spacing: 4) {
                    ForEach(Tab.allCases) { t in
                        Button { tab = t } label: {
                            Label(t.title, systemImage: t.icon)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 8)
                                .padding(.horizontal, 10)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .modifier(SidebarSelection(isSelected: tab == t))
                    }
                }
            }
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.top, 40)
        .padding(.bottom, 16)
        .frame(width: 200)
    }

    // MARK: - Tabs

    @ViewBuilder
    private var detail: some View {
        switch tab {
        case .general: generalTab
        case .shortcuts: shortcutsTab
        case .recording: recordingTab
        case .storage: storageTab
        case .about: aboutTab
        }
    }

    private var generalTab: some View {
        VStack(alignment: .leading, spacing: 18) {
            card("Appearance") {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Window transparency")
                        Spacer()
                        Text("\(Int((1 - settings.panelOpacity) * 100))%")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    // Slider shows transparency; the stored value is opacity.
                    Slider(value: Binding(
                        get: { 1 - settings.panelOpacity },
                        set: { settings.panelOpacity = 1 - $0 }
                    ), in: 0...(1 - AppSettings.panelOpacityRange.lowerBound))
                    HStack {
                        Text("Solid").font(.caption).foregroundStyle(.secondary)
                        Spacer()
                        Text("Transparent").font(.caption).foregroundStyle(.secondary)
                    }
                    Text("Changes the history window and this window instantly.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }

            card("Startup") {
                Toggle("Launch at Login", isOn: $settings.launchAtLogin)
                    .onChange(of: settings.launchAtLogin) { _, newValue in
                        setLaunchAtLogin(enabled: newValue)
                    }
                Toggle("Show Notifications", isOn: $settings.showNotifications)
            }

            card("Clipboard access (macOS)") {
                Text(accessStatusText)
                    .font(.callout)
                    .foregroundStyle(PasteboardAccess.state == .denied ? .red : .secondary)
                Button("Open Privacy & Security settings") { PasteboardAccess.openSettings() }
                    .buttonStyle(.link)
            }
        }
    }

    private var shortcutsTab: some View {
        VStack(alignment: .leading, spacing: 18) {
            card("Shortcuts") {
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
            }

            card("Pasting") {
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
        }
    }

    private var recordingTab: some View {
        VStack(alignment: .leading, spacing: 18) {
            card("What to record") {
                Toggle("Text", isOn: $settings.storeText)
                Toggle("Links", isOn: $settings.storeURLs)
                Toggle("Images", isOn: $settings.storeImages)
                Toggle("Ignore Universal Clipboard (copied on iPhone/iPad)", isOn: $settings.ignoreRemoteClipboard)

                HStack {
                    Text("Longest text kept")
                    Spacer()
                    Picker("", selection: $settings.maxTextBytes) {
                        Text("10 KB").tag(10_000)
                        Text("100 KB").tag(100_000)
                        Text("1 MB").tag(1_000_000)
                    }
                    .labelsHidden()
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

            card("Apps") {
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
        }
    }

    private var storageTab: some View {
        VStack(alignment: .leading, spacing: 18) {
            card("Storage") {
                HStack {
                    Text("Maximum Items")
                    Spacer()
                    Picker("", selection: $settings.maxItems) {
                        ForEach([50, 100, 200, 500, 1000, 2000], id: \.self) { Text("\($0)").tag($0) }
                    }
                    .labelsHidden()
                    .frame(width: 100)
                }
                HStack {
                    Text("Auto-delete after")
                    Spacer()
                    Picker("", selection: $settings.autoDeleteAfterDays) {
                        Text("1 day").tag(1)
                        Text("3 days").tag(3)
                        Text("7 days").tag(7)
                        Text("30 days").tag(30)
                        Text("Never").tag(0)
                    }
                    .labelsHidden()
                    .frame(width: 100)
                }
                Toggle("Clear history when quitting (pinned items stay)", isOn: $settings.clearOnQuit)
            }

            card("Backup") {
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
        }
    }

    private var aboutTab: some View {
        VStack(alignment: .leading, spacing: 18) {
            card("About") {
                HStack(spacing: 14) {
                    if let appIcon = NSImage(named: NSImage.applicationIconName) {
                        Image(nsImage: appIcon).resizable().frame(width: 64, height: 64)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(AppInfo.name).font(.title3.weight(.semibold))
                        Text("Version: \(AppInfo.fullVersion)").foregroundStyle(.secondary)
                    }
                }
                Text("Based on HappyCopy by Nguyen Huy Hoang.")
                    .font(.caption).foregroundStyle(.secondary)
                Link("github.com/BienKieu1411/ClipNest", destination: URL(string: "https://github.com/BienKieu1411/ClipNest")!)
                    .font(.caption)
            }

            Button(action: quitApp) {
                Label("Quit \(AppInfo.name)", systemImage: "power")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.bordered)
            .tint(.red)
            .keyboardShortcut("q", modifiers: .command)
        }
    }

    // MARK: - Pieces

    private func card<Content: View>(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.leading, 4)
            VStack(alignment: .leading, spacing: 12) {
                content()
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(cornerRadius: 16)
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

private struct SidebarSelection: ViewModifier {
    let isSelected: Bool
    func body(content: Content) -> some View {
        if isSelected {
            content.glassCard(cornerRadius: 12, tint: .accentColor, interactive: true)
        } else {
            content.foregroundStyle(.secondary)
        }
    }
}

// MARK: - Preview
struct SettingsView_Previews: PreviewProvider {
    static var previews: some View {
        SettingsView(monitor: ClipboardMonitor(store: ClipboardStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent("clipnest-preview"))))
    }
}
