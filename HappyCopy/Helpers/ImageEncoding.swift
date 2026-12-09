//
//  ImageEncoding.swift
//  Turns clipboard images into storable bytes (PNG, or JPEG when over the size cap).
//

import AppKit

enum ImageEncoding {
    static let maxBytes = 5_000_000

    struct Encoded {
        let data: Data
        let compressed: Bool
        let width: Int
        let height: Int
    }

    static func encode(_ image: NSImage) -> Encoded? {
        guard let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let png = bitmap.representation(using: .png, properties: [:]) else { return nil }

        if png.count <= maxBytes {
            return Encoded(data: png, compressed: false, width: bitmap.pixelsWide, height: bitmap.pixelsHigh)
        }
        guard let jpeg = compress(bitmap) else { return nil }
        return Encoded(data: jpeg, compressed: true, width: bitmap.pixelsWide, height: bitmap.pixelsHigh)
    }

    private static func compress(_ bitmap: NSBitmapImageRep) -> Data? {
        for quality in stride(from: 1.0, through: 0.1, by: -0.1) {
            let props: [NSBitmapImageRep.PropertyKey: Any] = [.compressionFactor: quality]
            if let data = bitmap.representation(using: .jpeg, properties: props), data.count <= maxBytes {
                return data
            }
        }
        return nil
    }
}
