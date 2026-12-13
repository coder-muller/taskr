import Foundation
import os
import Synchronization

/// On-disk shape. `version` lets a later release migrate old files.
nonisolated struct StoreFile: Codable, Sendable {
    var version = 1
    var lists: [TodoList]
}

/// Everything here is plain file I/O and runs anywhere; the Store decides when.
nonisolated enum Persistence {
    static let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.guilherme.taskr", category: "persistence")

    static let directory: URL = {
        // Code running outside the app bundle (a test, a benchmark) has no bundle id. It gets
        // its own folder so it can never read, overwrite or delete the app's real data.
        let id = Bundle.main.bundleIdentifier ?? "com.guilherme.taskr.unbundled"
        return URL.applicationSupportDirectory.appending(path: id, directoryHint: .isDirectory)
    }()
    static let dataURL = directory.appending(path: "data.json")
    static let attachmentsURL = directory.appending(path: "Attachments", directoryHint: .isDirectory)

    static func prepareDirectories() {
        do {
            try FileManager.default.createDirectory(at: attachmentsURL, withIntermediateDirectories: true)
        } catch {
            logger.error("Could not create \(attachmentsURL.path, privacy: .public): \(error.localizedDescription, privacy: .public)")
        }
    }

    static func encode(_ lists: [TodoList]) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(StoreFile(lists: lists))
    }

    static func decode(_ data: Data) throws -> [TodoList] {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(StoreFile.self, from: data).lists
    }

    /// Reads the saved lists. A missing file is a fresh start; an unreadable one is moved
    /// aside (never overwritten) and the app starts empty.
    static func load() -> [TodoList] {
        let fm = FileManager.default
        guard fm.fileExists(atPath: dataURL.path) else { return [] }
        do {
            return try decode(Data(contentsOf: dataURL))
        } catch {
            logger.error("Could not read data.json: \(error.localizedDescription, privacy: .public)")
            let stamp = Int(Date.now.timeIntervalSince1970)
            let aside = directory.appending(path: "data-corrupt-\(stamp).json")
            do {
                try fm.moveItem(at: dataURL, to: aside)
                logger.error("Moved the unreadable file to \(aside.lastPathComponent, privacy: .public)")
            } catch {
                logger.fault("Could not move the unreadable file aside: \(error.localizedDescription, privacy: .public)")
            }
            return []
        }
    }

    /// The newest revision on disk. Writes happen under this lock, so a write of an older
    /// revision that finishes late can never replace a newer file.
    private static let lastWritten = Mutex(-1)

    /// Atomic, so a crash mid-write leaves the previous file intact. Returns true when the
    /// file now holds this revision or a newer one.
    @discardableResult
    static func writeSync(_ data: Data, revision: Int) -> Bool {
        lastWritten.withLock { last in
            if revision < last { return true }
            do {
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                try data.write(to: dataURL, options: .atomic)
                last = revision
                return true
            } catch {
                logger.error("Could not save data.json: \(error.localizedDescription, privacy: .public)")
                return false
            }
        }
    }

    /// Encodes and writes off the main actor, so a big file never stalls the UI. A cancelled
    /// save (the app is quitting and writes the newer state itself) never lands.
    @concurrent
    static func save(_ lists: [TodoList], revision: Int) async -> Bool {
        do {
            let data = try encode(lists)
            guard !Task.isCancelled else { return false }
            return writeSync(data, revision: revision)
        } catch {
            logger.error("Could not encode lists: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }
}
