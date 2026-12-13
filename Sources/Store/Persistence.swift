import Foundation
import os

/// On-disk shape. `version` lets a later release migrate old files.
nonisolated struct StoreFile: Codable, Sendable {
    var version = 1
    var lists: [TodoList]
}

/// Everything here is plain file I/O and runs anywhere; the Store decides when.
nonisolated enum Persistence {
    static let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.guilherme.taskr", category: "persistence")

    static let directory: URL = {
        let id = Bundle.main.bundleIdentifier ?? "com.guilherme.taskr"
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

    /// Atomic, so a crash mid-write leaves the previous file intact.
    static func writeSync(_ data: Data) {
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try data.write(to: dataURL, options: .atomic)
        } catch {
            logger.error("Could not save data.json: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Encodes and writes off the main actor, so a big file never stalls the UI. A cancelled
    /// save (the app is quitting and writes the newer state itself) never lands.
    @concurrent
    static func save(_ lists: [TodoList]) async {
        do {
            let data = try encode(lists)
            guard !Task.isCancelled else { return }
            writeSync(data)
        } catch {
            logger.error("Could not encode lists: \(error.localizedDescription, privacy: .public)")
        }
    }
}
