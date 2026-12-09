//
//  ClipboardItem.swift
//  HappyCopy
//
//  Created by Nguyen Huy Hoang on 3/11/25.
//

import Foundation

enum ClipboardItemType: String, Codable {
    case text
    case url
    case image
}

struct SourceApp: Equatable {
    let name: String
    let bundleID: String
}

/// Content captured from the pasteboard, before the store turns it into an item.
enum ClipboardDraft {
    case text(String)
    case url(String)
    /// `data` is PNG, or JPEG when `compressed` is true.
    case image(Data, format: String?, compressed: Bool, width: Int, height: Int)
}

struct ClipboardItem: Identifiable, Codable, Equatable {
    let id: UUID
    let type: ClipboardItemType
    var timestamp: Date
    var pinned: Bool

    let text: String?
    let contentHash: String
    /// Case- and accent-folded text used by search (capped), or the preview for images.
    let searchText: String
    let previewText: String

    var sourceAppName: String?
    var sourceBundleID: String?

    // Images live in files next to items.json, never inside it.
    let imageFile: String?
    let thumbFile: String?
    let imageWidth: Int?
    let imageHeight: Int?
    let imageFormat: String?
    let isCompressed: Bool

    static let searchTextLimit = 4_000
    static let textPreviewLimit = 300

    var timeAgo: String {
        let seconds = Date().timeIntervalSince(timestamp)

        if seconds < 60 {
            return String(localized: "Just now")
        }

        if seconds < 3_600 {
            let minutes = Int(seconds / 60)
            return String(localized: "\(minutes)m ago")
        }

        if seconds < 86_400 {
            let hours = Int(seconds / 3600)
            return String(localized: "\(hours)h ago")
        }

        let days = Int(seconds / 86_400)
        return String(localized: "\(days)d ago")
    }
}

func normalizeImageFormat(_ format: String) -> String {
    let normalized = format.lowercased()

    switch normalized {
    case "jpg", "jpeg":
        return "JPEG"
    case "png":
        return "PNG"
    case "gif":
        return "GIF"
    case "heic", "heif":
        return "HEIC"
    case "tiff", "tif":
        return "TIFF"
    case "icns":
        return "ICNS"
    case "webp":
        return "WebP"
    default:
        return format.uppercased()
    }
}
