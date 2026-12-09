import Foundation

/// A queue of history items pasted one per shortcut press.
struct PasteStack {
    private(set) var ids: [UUID]
    private(set) var position = 0

    init(ids: [UUID]) { self.ids = ids }

    var remaining: Int { ids.count - position }
    var isFinished: Bool { remaining <= 0 }

    mutating func next() -> UUID? {
        guard !isFinished else { return nil }
        defer { position += 1 }
        return ids[position]
    }
}
