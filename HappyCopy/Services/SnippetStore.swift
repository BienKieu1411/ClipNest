//
//  SnippetStore.swift
//  Snippets live in their own file, so history rules (limits, auto-delete, clear on quit) never touch them.
//

import Foundation
import Combine

final class SnippetStore: ObservableObject {
    @Published private(set) var snippets: [Snippet] = []

    private let fileURL: URL
    private let ioQueue = DispatchQueue(label: "clipnest.snippets.io")

    init(directory: URL) {
        fileURL = directory.appendingPathComponent("snippets.json")
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        load()
    }

    @discardableResult
    func add(title: String, body: String) -> Snippet {
        let s = Snippet(title: title, body: body)
        snippets.append(s)
        save()
        return s
    }

    func update(_ snippet: Snippet) {
        guard let i = snippets.firstIndex(where: { $0.id == snippet.id }) else { return }
        snippets[i] = snippet
        save()
    }

    func delete(_ id: UUID) {
        snippets.removeAll { $0.id == id }
        save()
    }

    /// Waits for pending writes (used on quit and in tests).
    func flush() {
        ioQueue.sync {}
    }

    private func save() {
        let data = try? JSONEncoder().encode(snippets)
        let url = fileURL
        ioQueue.async {
            guard let data else { return }
            try? data.write(to: url, options: .atomic)
        }
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        if let decoded = try? JSONDecoder().decode([Snippet].self, from: data) {
            snippets = decoded
        } else {
            let bad = fileURL.appendingPathExtension("bad")
            try? FileManager.default.removeItem(at: bad)
            try? FileManager.default.moveItem(at: fileURL, to: bad)
        }
    }
}
