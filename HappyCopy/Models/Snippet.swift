//
//  Snippet.swift
//  A reusable piece of text with placeholders.
//

import Foundation

struct Snippet: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
    var body: String

    /// Replaces {date} {time} {datetime} {clipboard} {uuid} in one pass, so inserted
    /// clipboard text is never expanded again. Unknown placeholders stay as typed.
    func expanded(now: Date = Date(), clipboard: String?, uuid: UUID = UUID(), timeZone: TimeZone = .current) -> String {
        func format(_ pattern: String) -> String {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.timeZone = timeZone
            f.dateFormat = pattern
            return f.string(from: now)
        }
        let values: [String: String] = [
            "date": format("yyyy-MM-dd"),
            "time": format("HH:mm"),
            "datetime": format("yyyy-MM-dd HH:mm"),
            "clipboard": clipboard ?? "",
            "uuid": uuid.uuidString,
        ]
        var out = ""
        var rest = body[...]
        while let open = rest.firstIndex(of: "{") {
            out += rest[..<open]
            let after = rest.index(after: open)
            if let close = rest[after...].firstIndex(of: "}"), let v = values[String(rest[after..<close])] {
                out += v
                rest = rest[rest.index(after: close)...]
            } else {
                out += "{"
                rest = rest[after...]
            }
        }
        return out + rest
    }
}
