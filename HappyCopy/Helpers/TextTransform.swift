//
//  TextTransform.swift
//  One-shot text clean-ups offered in a row's context menu.
//

import Foundation
import SwiftUI

enum TextTransform: CaseIterable, Identifiable {
    case trim, uppercase, lowercase, titleCase, removeLineBreaks, sortLines, uniqueLines
    case jsonPretty, jsonMinify, urlEncode, urlDecode, base64Encode, base64Decode, stripTracking

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .trim: return "Trim whitespace"
        case .uppercase: return "UPPERCASE"
        case .lowercase: return "lowercase"
        case .titleCase: return "Title Case"
        case .removeLineBreaks: return "Remove line breaks"
        case .sortLines: return "Sort lines"
        case .uniqueLines: return "Remove duplicate lines"
        case .jsonPretty: return "Format JSON"
        case .jsonMinify: return "Minify JSON"
        case .urlEncode: return "URL-encode"
        case .urlDecode: return "URL-decode"
        case .base64Encode: return "Base64 encode"
        case .base64Decode: return "Base64 decode"
        case .stripTracking: return "Remove tracking parameters"
        }
    }

    private static let trackingParams: Set<String> = ["fbclid", "gclid", "dclid", "msclkid", "mc_eid", "igshid", "yclid", "_hsenc", "_hsmi"]

    /// The transformed text, or nil when it does not apply or would change nothing.
    func apply(_ s: String) -> String? {
        guard let out = transform(s), out != s else { return nil }
        return out
    }

    private func transform(_ s: String) -> String? {
        switch self {
        case .trim: return s.trimmingCharacters(in: .whitespacesAndNewlines)
        case .uppercase: return s.uppercased()
        case .lowercase: return s.lowercased()
        case .titleCase: return s.capitalized
        case .removeLineBreaks:
            return s.components(separatedBy: .newlines).filter { !$0.isEmpty }.joined(separator: " ")
        case .sortLines:
            return s.components(separatedBy: "\n").sorted().joined(separator: "\n")
        case .uniqueLines:
            var seen = Set<String>()
            return s.components(separatedBy: "\n").filter { seen.insert($0).inserted }.joined(separator: "\n")
        case .jsonPretty: return Self.json(s, options: [.prettyPrinted, .sortedKeys])
        case .jsonMinify: return Self.json(s, options: [.sortedKeys])
        case .urlEncode: return s.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-._~")))
        case .urlDecode: return s.removingPercentEncoding
        case .base64Encode: return Data(s.utf8).base64EncodedString()
        case .base64Decode:
            guard let d = Data(base64Encoded: s.trimmingCharacters(in: .whitespacesAndNewlines)) else { return nil }
            return String(data: d, encoding: .utf8)
        case .stripTracking: return Self.stripTracking(s)
        }
    }

    private static func json(_ s: String, options: JSONSerialization.WritingOptions) -> String? {
        guard let data = s.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]),
              JSONSerialization.isValidJSONObject(obj),
              let out = try? JSONSerialization.data(withJSONObject: obj, options: options) else { return nil }
        return String(data: out, encoding: .utf8)
    }

    private static func stripTracking(_ s: String) -> String? {
        let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
        guard CaptureFilter.isURL(trimmed), var comps = URLComponents(string: trimmed), let items = comps.queryItems else { return nil }
        let kept = items.filter { item in
            let n = item.name.lowercased()
            return !(n.hasPrefix("utm_") || trackingParams.contains(n))
        }
        guard kept.count != items.count else { return nil }
        comps.queryItems = kept.isEmpty ? nil : kept
        return comps.string
    }
}
