//
//  SearchFolding.swift
//  Case- and accent-insensitive text for search; handles Vietnamese đ and NFC/NFD spellings.
//

import Foundation

enum SearchFolding {
    static func fold(_ s: String) -> String {
        s.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
            .replacingOccurrences(of: "đ", with: "d")
    }
}
