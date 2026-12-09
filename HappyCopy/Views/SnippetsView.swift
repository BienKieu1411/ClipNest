//
//  SnippetsView.swift
//  Saved snippets: click to copy (and paste), with {date} {time} {datetime} {clipboard} {uuid} placeholders.
//

import SwiftUI

struct SnippetsView: View {
    @ObservedObject var store: SnippetStore
    /// Receives the expanded text.
    var onUse: (String) -> Void
    var onBack: () -> Void

    @State private var editing: Snippet?
    @State private var isNew = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: onBack) {
                    Label("History", systemImage: "chevron.left")
                }
                .buttonStyle(.plain)
                Spacer()
                Button {
                    editing = Snippet(title: "", body: "")
                    isNew = true
                } label: {
                    Image(systemName: "plus")
                }
                .buttonStyle(.plain)
                .help("New snippet")
            }
            .padding(12)

            Divider()

            if let snippet = editing {
                editor(snippet)
            } else if store.snippets.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "text.badge.plus").font(.largeTitle).foregroundStyle(.secondary)
                    Text("No snippets yet").foregroundStyle(.secondary)
                    Text("Placeholders: {date} {time} {datetime} {clipboard} {uuid}")
                        .font(.caption2).foregroundStyle(.tertiary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(store.snippets) { snippet in
                            row(snippet)
                        }
                    }
                    .padding()
                }
            }
        }
    }

    private func row(_ snippet: Snippet) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(snippet.title.isEmpty ? String(snippet.body.prefix(30)) : snippet.title).fontWeight(.medium)
                Text(snippet.body).font(.caption).foregroundStyle(.secondary).lineLimit(2)
            }
            Spacer()
            Button {
                editing = snippet
                isNew = false
            } label: { Image(systemName: "pencil") }
                .buttonStyle(.plain)
            Button { store.delete(snippet.id) } label: { Image(systemName: "trash") }
                .buttonStyle(.plain)
        }
        .padding(10)
        .glassCard(cornerRadius: 16, interactive: true)
        .contentShape(Rectangle())
        .onTapGesture {
            let clip = NSPasteboard.general.string(forType: .string)
            onUse(snippet.expanded(clipboard: clip))
        }
    }

    private func editor(_ snippet: Snippet) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("Title", text: Binding(get: { editing?.title ?? "" }, set: { editing?.title = $0 }))
                .textFieldStyle(.roundedBorder)
            TextEditor(text: Binding(get: { editing?.body ?? "" }, set: { editing?.body = $0 }))
                .font(.body)
                .scrollContentBackground(.hidden)
                .padding(6)
                .frame(minHeight: 120)
                .glassCard(cornerRadius: 10)
            Text("Placeholders: {date} {time} {datetime} {clipboard} {uuid}")
                .font(.caption2).foregroundStyle(.secondary)
            HStack {
                Button("Cancel") { editing = nil }
                Spacer()
                Button("Save") {
                    guard let s = editing, !s.body.isEmpty else { return }
                    if isNew { store.add(title: s.title, body: s.body) } else { store.update(s) }
                    editing = nil
                }
                .keyboardShortcut(.defaultAction)
                .disabled((editing?.body ?? "").isEmpty)
            }
            Spacer()
        }
        .padding()
    }
}
