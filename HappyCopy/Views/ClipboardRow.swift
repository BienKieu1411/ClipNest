//
//  ClipboardRow.swift
//  One history row plus its helper views.
//

import SwiftUI
import AppKit

struct ClipboardItemRow: View {
    let item: ClipboardItem
    let store: ClipboardStore
    let isSelected: Bool
    /// 0-based position among visible items; the first nine show a ⌘1…⌘9 hint.
    let position: Int
    let onCopy: () -> Void
    let onDelete: () -> Void
    let onTogglePin: () -> Void
    var onTransform: (TextTransform) -> Void = { _ in }
    var isChecked = false
    var onToggleCheck: () -> Void = {}

    @State private var isHovered = false
    @State private var showImagePreview = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            switch item.type {
            case .text: textContent
            case .url: urlContent
            case .image: imageContent
            }

            HStack(alignment: .center, spacing: 6) {
                Image(systemName: typeIcon)
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                Text(item.timeAgo)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if let app = item.sourceAppName {
                    Text("· \(app)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer()

                if isHovered {
                    if item.type == .image {
                        Button(action: { showImagePreview = true }) {
                            Image(systemName: "light.panel").font(.caption)
                        }
                        .buttonStyle(.plain)
                        .help("Preview image")
                    }

                    Button(action: onDelete) {
                        Image(systemName: "trash").font(.caption)
                    }
                    .buttonStyle(.plain)
                    .help("Delete")
                }

                if isHovered || item.pinned {
                    Button(action: onTogglePin) {
                        Image(systemName: item.pinned ? "pin.fill" : "pin").font(.caption)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(item.pinned ? Color.accentColor : Color.secondary)
                    .help(item.pinned ? "Unpin" : "Pin")
                }

                if position < 9 {
                    Text("⌘\(position + 1)")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }

            Divider()
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(RowGlass(isSelected: isSelected, isHovered: isHovered))
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
        .onTapGesture { onCopy() }
        .overlay(alignment: .topTrailing) {
            if isChecked || isHovered {
                Button(action: onToggleCheck) {
                    Image(systemName: isChecked ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(isChecked ? Color.accentColor : Color.secondary)
                }
                .buttonStyle(.plain)
                .padding(6)
                .help("Select (⌘S)")
            }
        }
        .contextMenu {
            Button(isChecked ? "Deselect" : "Select", action: onToggleCheck)
            Button(item.pinned ? "Unpin" : "Pin", action: onTogglePin)
            if item.type != .image, let text = item.text {
                Menu("Transform") {
                    ForEach(TextTransform.allCases.filter { $0.apply(text) != nil }) { t in
                        Button(t.title) { onTransform(t) }
                    }
                }
            }
            Divider()
            Button("Delete", role: .destructive, action: onDelete)
        }
        .popover(isPresented: $showImagePreview, arrowEdge: .trailing) {
            if let image = ThumbnailCache.shared.fullImage(for: item, store: store) {
                ImagePreview(image: image, preview: item.previewText)
            }
        }
    }

    private var typeIcon: String {
        switch item.type {
        case .text: return "doc.text"
        case .url: return "link"
        case .image: return "photo"
        }
    }

    private var textContent: some View {
        Text(item.previewText)
            .font(.body)
            .lineLimit(3)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var urlContent: some View {
        VStack(alignment: .leading, spacing: 4) {
            ClickableURL(urlString: item.text ?? "")

            Text(item.previewText)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    private var imageContent: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let image = ThumbnailCache.shared.thumbnail(for: item, store: store) {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(maxWidth: .infinity, maxHeight: 150)
                    .cornerRadius(4)
            } else {
                // Thumbnail file missing or unreadable: keep the row usable.
                Image(systemName: "photo.badge.exclamationmark")
                    .font(.largeTitle)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 60)
            }

            Text(item.previewText)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Image Preview
struct ImagePreview: View {
    let image: NSImage
    let preview: String
    @Environment(\.dismiss) var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Image Preview")
                    .font(.headline)

                Spacer()

                Button(action: { dismiss() }) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                        .font(.title3)
                }
                .buttonStyle(.plain)
                .help("Close")
            }
            .padding()
            .background(Color(NSColor.controlBackgroundColor))

            Divider()

            ScrollView([.horizontal, .vertical]) {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(maxWidth: 800, maxHeight: 600)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(NSColor.textBackgroundColor))

            Text(preview)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .padding()
                .frame(maxWidth: .infinity)
                .background(Color(NSColor.controlBackgroundColor))
        }
        .frame(minWidth: 500, minHeight: 400)
    }
}

// MARK: - Clickable URL
struct ClickableURL: View {
    let urlString: String
    @State private var isHovered = false

    var body: some View {
        Text(urlString)
            .font(.body)
            .lineLimit(3)
            .foregroundStyle(Color(NSColor.linkColor))
            .underline(isHovered)
            .onHover { isHovered = $0 }
            .onTapGesture { openURL() }
            .cursor(NSCursor.pointingHand)
            .help("Click to open in browser")
    }

    private func openURL() {
        guard let url = URL(string: urlString) else { return }
        NSWorkspace.shared.open(url)
    }
}

/// Pushes/pops the cursor exactly once per hover, so push and pop stay balanced even if the
/// view disappears while hovered.
private struct CursorModifier: ViewModifier {
    let cursor: NSCursor
    @State private var pushed = false

    func body(content: Content) -> some View {
        content
            .onHover { hovering in
                if hovering && !pushed {
                    cursor.push()
                    pushed = true
                } else if !hovering && pushed {
                    NSCursor.pop()
                    pushed = false
                }
            }
            .onDisappear {
                if pushed {
                    NSCursor.pop()
                    pushed = false
                }
            }
    }
}

extension View {
    func cursor(_ cursor: NSCursor) -> some View {
        modifier(CursorModifier(cursor: cursor))
    }
}


/// Glass only on the selected or hovered row: one glass layer per interaction, not one per row.
private struct RowGlass: ViewModifier {
    let isSelected: Bool
    let isHovered: Bool

    func body(content: Content) -> some View {
        if isSelected {
            content.glassCard(cornerRadius: 10, tint: .accentColor, interactive: true)
        } else if isHovered {
            content.glassCard(cornerRadius: 10, interactive: true)
        } else {
            content
        }
    }
}
