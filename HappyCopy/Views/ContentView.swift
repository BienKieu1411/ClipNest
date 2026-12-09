//
//  ContentView.swift
//  HappyCopy
//
//  Created by Nguyen Huy Hoang on 3/11/25.
//

import SwiftUI

struct ContentView: View {
    @ObservedObject var monitor: ClipboardMonitor
    /// Called after an item was copied (the host closes the popover and may paste).
    var snippets: SnippetStore
    var onChosen: () -> Void = {}
    var onClose: () -> Void = {}
    var onOpenSettings: () -> Void = {}

    @State private var searchText = ""
    @State private var query = ""
    @State private var selectedFilter: ClipboardItemType? = nil
    @State private var selectedID: UUID?
    @State private var showSnippets = false
    @State private var checked = Set<UUID>()
    @State private var sourceFilter: String? = nil
    @State private var separator: JoinSeparator = .newline
    @FocusState private var searchFocused: Bool

    private var filteredItems: [ClipboardItem] {
        var items = monitor.items

        if let filter = selectedFilter {
            items = items.filter { $0.type == filter }
        }

        if let source = sourceFilter {
            items = items.filter { $0.sourceAppName == source }
        }

        if !query.isEmpty {
            let needle = SearchFolding.fold(query)
            items = items.filter { $0.searchText.contains(needle) }
        }

        return items
    }

    var body: some View {
        let items = filteredItems

        Group {
            if showSnippets {
                SnippetsView(store: snippets, onUse: { text in
                    monitor.copyText(text)
                    showSnippets = false
                    onChosen()
                }, onBack: { showSnippets = false })
            } else {
                historyBody(items)
            }
        }
        .task(id: searchText) {
            if searchText.isEmpty {
                query = ""
            } else {
                try? await Task.sleep(for: .milliseconds(150))
                guard !Task.isCancelled else { return }
                query = searchText
            }
        }
        .onChange(of: query) { _, _ in selectedID = filteredItems.first?.id }
        .onChange(of: selectedFilter) { _, _ in selectedID = filteredItems.first?.id }
        .onChange(of: sourceFilter) { _, _ in selectedID = filteredItems.first?.id }
        .onReceive(NotificationCenter.default.publisher(for: .popoverDidShow)) { _ in
            searchText = ""
            query = ""
            selectedFilter = nil
            sourceFilter = nil
            showSnippets = false
            selectedID = monitor.items.first?.id
            searchFocused = true
        }
        .onAppear {
            selectedID = monitor.items.first?.id
            searchFocused = true
        }
    }

    private func historyBody(_ items: [ClipboardItem]) -> some View {
        VStack(spacing: 0) {
            headerView(items)

            Divider()

            if PasteboardAccess.state == .denied {
                Button {
                    PasteboardAccess.openSettings()
                } label: {
                    Label("macOS blocks clipboard access. Click to fix.", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(8)
                        .glassCard(cornerRadius: 10, tint: .orange)
                        .padding(.horizontal, 8)
                }
                .buttonStyle(.plain)
            }

            searchFilterBar

            Divider()

            if items.isEmpty {
                emptyStateView
            } else {
                listView(items)
            }

            if !checked.isEmpty { selectionBar(items) }
        }
    }

    // MARK: - Header

    private func headerView(_ items: [ClipboardItem]) -> some View {
        GlassGroup(spacing: 10) {
            HStack(spacing: 8) {
                Text(AppInfo.name)
                    .font(.headline)
                    .padding(.trailing, 4)

                Button(action: onOpenSettings) {
                    Image(systemName: "gearshape").foregroundStyle(.secondary).glassCircle()
                }
                .buttonStyle(.plain)
                .help("Settings")

                pauseMenu

                Button { showSnippets = true } label: {
                    Image(systemName: "text.badge.plus").foregroundStyle(.secondary).glassCircle()
                }
                .buttonStyle(.plain)
                .help("Snippets")

                Spacer()

                Text(countText(items))
                    .font(.caption.monospacedDigit())
                    .padding(.horizontal, 10)
                    .frame(height: 24)
                    .glassCard(cornerRadius: 12)

                Button(action: { deleteItems(items) }) {
                    Image(systemName: "trash").foregroundStyle(.secondary).glassCircle()
                }
                .buttonStyle(.plain)
                .help(deleteTooltip(items))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    private var pauseMenu: some View {
        Menu {
            if monitor.isPaused {
                Button("Resume recording") { monitor.resume() }
            } else {
                Button("Pause for 5 minutes") { monitor.pauseFor(minutes: 5) }
                Button("Pause for 30 minutes") { monitor.pauseFor(minutes: 30) }
                Button("Pause for 1 hour") { monitor.pauseFor(minutes: 60) }
                Button("Pause until resumed") { monitor.pauseUntilResumed() }
            }
            Button(monitor.ignoreNextArmed ? "Recording the next copy again" : "Ignore the next copy") {
                if monitor.ignoreNextArmed { monitor.cancelIgnoreNext() } else { monitor.ignoreNextCopy() }
            }
            Divider()
            Button("Clear the last 5 minutes") { monitor.clearLast(minutes: 5) }
            Button("Clear the last 15 minutes") { monitor.clearLast(minutes: 15) }
            Button("Clear the last hour") { monitor.clearLast(minutes: 60) }
        } label: {
            Image(systemName: monitor.isPaused ? "pause.fill" : (monitor.ignoreNextArmed ? "eye.slash" : "pause"))
                .foregroundStyle(monitor.isPaused || monitor.ignoreNextArmed ? Color.orange : Color.secondary)
                .glassCircle()
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help(monitor.isPaused ? "Recording is paused" : "Pause recording")
    }

    private var isFiltering: Bool { selectedFilter != nil || sourceFilter != nil || !query.isEmpty }

    private func countText(_ items: [ClipboardItem]) -> String {
        isFiltering ? "\(items.count) / \(monitor.items.count)" : "\(monitor.items.count)"
    }

    private func deleteTooltip(_ items: [ClipboardItem]) -> String {
        if isFiltering {
            let count = items.filter { !$0.pinned }.count
            return count == 1 ? String(localized: "Delete 1 item") : String(localized: "Delete \(count) items")
        }
        return String(localized: "Clear unpinned")
    }

    private func deleteItems(_ items: [ClipboardItem]) {
        if !isFiltering {
            monitor.clearAll()
        } else {
            items.filter { !$0.pinned }.forEach(monitor.deleteItem)
            searchText = ""
            selectedFilter = nil
            sourceFilter = nil
        }
    }

    // MARK: - Search and filter

    private var searchFilterBar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                    .font(.caption)

                TextField("Search", text: $searchText)
                    .textFieldStyle(.plain)
                    .font(.body)
                    .focused($searchFocused)
                    .onKeyPress(phases: [.down, .repeat]) { handleKey($0) }
                    // Fallbacks in case the text field consumes these keys before onKeyPress sees them.
                    .onSubmit {
                        if let item = filteredItems.first(where: { $0.id == selectedID }) { choose(item) }
                    }
                    .onExitCommand { onClose() }
                    .onMoveCommand { direction in
                        switch direction {
                        case .up: moveSelection(-1, in: filteredItems)
                        case .down: moveSelection(1, in: filteredItems)
                        default: break
                        }
                    }
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 10)
            .glassCard(cornerRadius: 16)

            Menu {
                Button(action: { selectedFilter = nil }) {
                    Label("All", systemImage: "square.stack.3d.up")
                }

                Divider()

                Button(action: { selectedFilter = .text }) {
                    Label("Text", systemImage: "doc.text")
                }

                Button(action: { selectedFilter = .image }) {
                    Label("Image", systemImage: "photo")
                }

                Button(action: { selectedFilter = .url }) {
                    Label("URL", systemImage: "link")
                }
            } label: {
                HStack {
                    Text(filterLabel)
                        .font(.caption2)

                    Spacer()

                    Image(systemName: "chevron.down")
                        .font(.caption2)
                }
                .padding(.horizontal, 10)
                .frame(width: 92, height: 30)
                .glassCard(cornerRadius: 15, interactive: true)
            }
            .buttonStyle(.plain)
            .help("Filter by type")

            Menu {
                Button("All apps") { sourceFilter = nil }
                Divider()
                ForEach(sourceApps, id: \.self) { name in
                    Button(name) { sourceFilter = name }
                }
            } label: {
                Image(systemName: sourceFilter == nil ? "line.3.horizontal.decrease" : "line.3.horizontal.decrease.circle.fill")
                    .foregroundStyle(sourceFilter == nil ? Color.secondary : Color.accentColor)
                    .glassCircle(size: 30)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Filter by app")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 1)
    }

    private var sourceApps: [String] {
        Array(Set(monitor.items.compactMap(\.sourceAppName))).sorted()
    }

    private var filterLabel: String {
        switch selectedFilter {
        case .none: return String(localized: "All")
        case .text: return String(localized: "Text")
        case .image: return String(localized: "Image")
        case .url: return String(localized: "URL")
        }
    }

    // MARK: - Keyboard

    private func handleKey(_ press: KeyPress) -> KeyPress.Result {
        let items = filteredItems
        let command = press.modifiers.contains(.command)

        switch press.key {
        case .upArrow:
            moveSelection(-1, in: items)
            return .handled
        case .downArrow:
            moveSelection(1, in: items)
            return .handled
        case .return:
            if let item = items.first(where: { $0.id == selectedID }) { choose(item) }
            return .handled
        case .escape:
            onClose()
            return .handled
        case .delete where command:
            if let item = items.first(where: { $0.id == selectedID }) { delete(item, in: items) }
            return .handled
        default:
            break
        }

        guard command, let ch = press.characters.lowercased().first else { return .ignored }

        if ch == "s" {
            if let id = selectedID { toggleCheck(id) }
            return .handled
        }
        if ch == "p" {
            if let id = selectedID { monitor.store.togglePin(id) }
            return .handled
        }
        if let n = ch.wholeNumberValue, (1...9).contains(n), n - 1 < items.count {
            choose(items[n - 1])
            return .handled
        }
        return .ignored
    }

    private func moveSelection(_ delta: Int, in items: [ClipboardItem]) {
        guard !items.isEmpty else { return }
        let current = items.firstIndex { $0.id == selectedID } ?? (delta > 0 ? -1 : items.count)
        selectedID = items[min(max(current + delta, 0), items.count - 1)].id
    }

    private func toggleCheck(_ id: UUID) {
        if checked.contains(id) { checked.remove(id) } else { checked.insert(id) }
    }

    private func selectionBar(_ items: [ClipboardItem]) -> some View {
        // Keep the list order, and ignore items that are no longer in history.
        let chosen = monitor.items.filter { checked.contains($0.id) }
        return VStack(spacing: 8) {
            HStack(spacing: 8) {
                Text("\(chosen.count) selected").font(.callout.weight(.medium))
                Spacer()
                Picker("", selection: $separator) {
                    Text("New line").tag(JoinSeparator.newline)
                    Text("Space").tag(JoinSeparator.space)
                    Text("Comma").tag(JoinSeparator.comma)
                    Text("None").tag(JoinSeparator.none)
                }
                .labelsHidden()
                .fixedSize()
                Button { checked = [] } label: {
                    Image(systemName: "xmark").font(.caption.weight(.semibold)).foregroundStyle(.secondary).glassCircle(size: 24)
                }
                .buttonStyle(.plain)
            }
            GlassGroup(spacing: 8) {
                HStack(spacing: 8) {
                    Button {
                        if monitor.copyJoined(chosen, separator: separator) {
                            checked = []
                            onChosen()
                        }
                    } label: {
                        Label("Copy joined", systemImage: "doc.on.doc").frame(maxWidth: .infinity)
                    }
                    Button {
                        monitor.startStack(chosen)
                        checked = []
                        onClose()
                    } label: {
                        Label("Start stack", systemImage: "square.stack.3d.down.right").frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(GlassActionStyle())
            }
        }
        .padding(12)
        .glassCard(cornerRadius: 20)
        .padding(10)
    }

    private func choose(_ item: ClipboardItem) {
        monitor.copyItem(item)
        onChosen()
    }

    private func delete(_ item: ClipboardItem, in items: [ClipboardItem]) {
        if let index = items.firstIndex(where: { $0.id == item.id }) {
            let next = items.indices.contains(index + 1) ? items[index + 1] : (index > 0 ? items[index - 1] : nil)
            selectedID = next?.id
        }
        monitor.deleteItem(item)
    }

    // MARK: - List

    private func listView(_ items: [ClipboardItem]) -> some View {
        let pinned = items.filter { $0.pinned }
        let others = items.filter { !$0.pinned }

        return ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 8) {
                    if !pinned.isEmpty {
                        sectionHeader("Pinned")
                        ForEach(pinned) { row($0, in: items) }
                        if !others.isEmpty { sectionHeader("Recent") }
                    }
                    ForEach(others) { row($0, in: items) }
                }
                .padding()
            }
            .onChange(of: selectedID) { _, id in
                if let id { proxy.scrollTo(id) }
            }
        }
    }

    private func sectionHeader(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .font(.caption)
            .fontWeight(.semibold)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
    }

    private func row(_ item: ClipboardItem, in items: [ClipboardItem]) -> some View {
        ClipboardItemRow(
            item: item,
            store: monitor.store,
            isSelected: selectedID == item.id,
            position: items.firstIndex { $0.id == item.id } ?? 0,
            onCopy: { choose(item) },
            onDelete: { delete(item, in: items) },
            onTogglePin: { monitor.store.togglePin(item.id) },
            onTransform: { t in
                if monitor.applyTransform(t, to: item) { onChosen() }
            },
            isChecked: checked.contains(item.id),
            onToggleCheck: { toggleCheck(item.id) }
        )
        .id(item.id)
    }

    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "sparkle.text.clipboard")
                .font(.system(size: 60))
                .foregroundStyle(.secondary)

            Text("No clipboard history")
                .font(.headline)

            Text("Copy something to get started")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Preview
struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView(monitor: ClipboardMonitor(store: ClipboardStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent("clipnest-preview"))),
                    snippets: SnippetStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent("clipnest-preview")))
            .frame(width: 350, height: 500)
    }
}
