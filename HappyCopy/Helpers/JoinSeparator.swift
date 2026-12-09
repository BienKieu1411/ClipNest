import Foundation

enum JoinSeparator: CaseIterable, Identifiable {
    case newline, space, comma, none
    var id: Self { self }
    var value: String {
        switch self {
        case .newline: return "\n"
        case .space: return " "
        case .comma: return ", "
        case .none: return ""
        }
    }
    func join(_ parts: [String]) -> String { parts.joined(separator: value) }
}
