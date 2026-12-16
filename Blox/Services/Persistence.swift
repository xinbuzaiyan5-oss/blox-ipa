import Foundation
import UIKit

struct PersistenceLoadResult {
    var snapshot: StoreSnapshot?
    var warning: String?
}

final class PersistenceStore {
    static let shared = PersistenceStore()

    private let fileManager = FileManager.default
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder
    private let queue = DispatchQueue(label: "com.blox.persistence", qos: .utility)

    private init() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        self.encoder = encoder

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        self.decoder = decoder

        try? fileManager.createDirectory(
            at: directoryURL,
            withIntermediateDirectories: true
        )
    }

    var directoryURL: URL {
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        return base.appendingPathComponent("Blox", isDirectory: true)
    }

    var storeURL: URL {
        directoryURL.appendingPathComponent("store.json", isDirectory: false)
    }

    func load() -> PersistenceLoadResult {
        guard fileManager.fileExists(atPath: storeURL.path) else {
            return PersistenceLoadResult(snapshot: nil, warning: nil)
        }
        do {
            let data = try Data(contentsOf: storeURL)
            let snapshot = try decoder.decode(StoreSnapshot.self, from: data)
            return PersistenceLoadResult(snapshot: snapshot, warning: nil)
        } catch {
            let backup = backupCorruptFile()
            let message: String
            if let backup {
                message = "Your saved local profile couldn't be read. The app started fresh and kept a backup at \(backup.lastPathComponent)."
            } else {
                message = "Your saved local profile couldn't be read. The app started fresh."
            }
            return PersistenceLoadResult(snapshot: nil, warning: message)
        }
    }

    func save(_ snapshot: StoreSnapshot) throws {
        try queue.sync {
            try fileManager.createDirectory(
                at: directoryURL,
                withIntermediateDirectories: true
            )
            var updated = snapshot
            updated.savedAt = Date()
            let data = try encoder.encode(updated)
            try data.write(to: storeURL, options: [.atomic])
        }
    }

    func reset() throws {
        if fileManager.fileExists(atPath: storeURL.path) {
            try fileManager.removeItem(at: storeURL)
        }
    }

    func exportURL(for snapshot: StoreSnapshot) throws -> URL {
        try queue.sync {
            try fileManager.createDirectory(
                at: directoryURL,
                withIntermediateDirectories: true
            )
            let data = try encoder.encode(snapshot)
            let filename = "Blox-\(Self.fileStamp.string(from: Date())).json"
            let url = fileManager.temporaryDirectory.appendingPathComponent(filename)
            try data.write(to: url, options: [.atomic])
            return url
        }
    }

    func decodeSnapshot(from url: URL) throws -> StoreSnapshot {
        let data = try Data(contentsOf: url)
        return try decoder.decode(StoreSnapshot.self, from: data)
    }

    private func backupCorruptFile() -> URL? {
        guard fileManager.fileExists(atPath: storeURL.path) else { return nil }
        let backup = directoryURL.appendingPathComponent(
            "store.corrupt-\(Self.fileStamp.string(from: Date())).json"
        )
        do {
            try fileManager.moveItem(at: storeURL, to: backup)
            return backup
        } catch {
            return nil
        }
    }

    private static let fileStamp: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter
    }()
}

// MARK: - Image cache

final class ImageCache {
    static let shared = ImageCache()
    private let cache = NSCache<NSURL, UIImage>()

    private init() {
        cache.countLimit = 220
        cache.totalCostLimit = 90 * 1024 * 1024
    }

    func image(for url: URL) -> UIImage? {
        cache.object(forKey: url as NSURL)
    }

    func insert(_ image: UIImage, for url: URL) {
        let cost = Int(image.size.width * image.size.height * 4)
        cache.setObject(image, forKey: url as NSURL, cost: cost)
    }

    func removeAll() {
        cache.removeAllObjects()
    }
}
