//
//  HistoryArchive.swift
//  Export/import of history as one .clipnest JSON file, optionally encrypted with a passphrase
//  (PBKDF2-SHA256, 200k rounds, then AES-GCM).
//

import Foundation
import CryptoKit
import CommonCrypto

struct ArchivedItem {
    var item: ClipboardItem
    var imageData: Data?
}

enum HistoryArchive {
    enum ArchiveError: Error { case wrongPassphraseOrCorrupt, notAnArchive, passphraseRequired }

    private struct Entry: Codable {
        var type: ClipboardItemType
        var text: String?
        var pinned: Bool
        var timestamp: Date
        var sourceAppName: String?
        var sourceBundleID: String?
        var image: Data?
        var imageFormat: String?
        var width: Int?
        var height: Int?
        var compressed: Bool
        var contentHash: String
    }

    private struct Envelope: Codable {
        var app = "ClipNest"
        var version = 1
        var encrypted: Bool
        var items: [Entry]?
        var salt: Data?
        var box: Data?
    }

    static func export(items: [ClipboardItem], imageData: (ClipboardItem) -> Data?, passphrase: String?) throws -> Data {
        let entries = items.map { i in
            Entry(type: i.type, text: i.text, pinned: i.pinned, timestamp: i.timestamp,
                  sourceAppName: i.sourceAppName, sourceBundleID: i.sourceBundleID,
                  image: i.type == .image ? imageData(i) : nil, imageFormat: i.imageFormat,
                  width: i.imageWidth, height: i.imageHeight, compressed: i.isCompressed, contentHash: i.contentHash)
        }
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        guard let passphrase, !passphrase.isEmpty else {
            return try enc.encode(Envelope(encrypted: false, items: entries))
        }
        let salt = Data((0..<16).map { _ in UInt8.random(in: 0...255) })
        let key = derive(passphrase, salt: salt)
        let sealed = try AES.GCM.seal(try enc.encode(entries), using: key)
        return try enc.encode(Envelope(encrypted: true, salt: salt, box: sealed.combined))
    }

    static func importItems(_ data: Data, passphrase: String?) throws -> [ArchivedItem] {
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        guard let env = try? dec.decode(Envelope.self, from: data), env.app == "ClipNest" else { throw ArchiveError.notAnArchive }
        var entries: [Entry]
        if env.encrypted {
            guard let passphrase, !passphrase.isEmpty else { throw ArchiveError.passphraseRequired }
            guard let salt = env.salt, let box = env.box,
                  let sealed = try? AES.GCM.SealedBox(combined: box),
                  let plain = try? AES.GCM.open(sealed, using: derive(passphrase, salt: salt)),
                  let decoded = try? dec.decode([Entry].self, from: plain) else { throw ArchiveError.wrongPassphraseOrCorrupt }
            entries = decoded
        } else {
            guard let plain = env.items else { throw ArchiveError.notAnArchive }
            entries = plain
        }
        return entries.map { e in
            let item = ClipboardItem(id: UUID(), type: e.type, timestamp: e.timestamp, pinned: e.pinned, text: e.text,
                                     contentHash: e.contentHash, searchText: "", previewText: "",
                                     sourceAppName: e.sourceAppName, sourceBundleID: e.sourceBundleID,
                                     imageFile: nil, thumbFile: nil, imageWidth: e.width, imageHeight: e.height,
                                     imageFormat: e.imageFormat, isCompressed: e.compressed)
            return ArchivedItem(item: item, imageData: e.image)
        }
    }

    private static func derive(_ passphrase: String, salt: Data) -> SymmetricKey {
        var out = [UInt8](repeating: 0, count: 32)
        let pw = Array(passphrase.utf8)
        _ = salt.withUnsafeBytes { s in
            CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2), pw.map { Int8(bitPattern: $0) }, pw.count,
                                 s.bindMemory(to: UInt8.self).baseAddress, salt.count,
                                 CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), 200_000, &out, out.count)
        }
        return SymmetricKey(data: out)
    }
}
