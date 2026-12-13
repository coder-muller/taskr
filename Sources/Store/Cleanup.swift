import Foundation
import os
import SwiftUI

extension CleanupInterval {
    /// `@AppStorage` key shared by onboarding, Settings and the Store.
    static let key = "cleanupInterval"

    /// The interval currently chosen, read straight from the defaults.
    static var current: CleanupInterval {
        CleanupInterval(rawValue: UserDefaults.standard.integer(forKey: key)) ?? .never
    }

    var seconds: TimeInterval { TimeInterval(rawValue) * 86_400 }
}

extension Store {
    private nonisolated static let cleanupLogger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.guilherme.taskr", category: "cleanup")

    /// The longest the cleanup task sleeps, so a clock change or a long system sleep is
    /// noticed within the hour even without the app becoming active.
    private static let maxCleanupSleep: TimeInterval = 3_600

    /// Files younger than this may still be mid-copy, so the sweep leaves them alone.
    private nonisolated static let sweepGrace: TimeInterval = 60

    // MARK: Auto-delete

    /// Deletes expired completed tasks (one mutation, one save), then schedules the next run.
    /// Safe to call as often as needed: launch, a setting change, becoming active.
    func runCleanup() {
        let interval = CleanupInterval.current
        guard interval != .never else {
            stopCleanup()
            return
        }

        let cutoff = Date.now.addingTimeInterval(-interval.seconds)
        var expired: [Attachment] = []
        var next: [TodoList] = []
        var changed = false

        // Single pass over every task; lists without anything to remove are left untouched.
        for list in lists {
            guard list.todos.contains(where: { $0.completedAt.map { $0 <= cutoff } ?? false }) else {
                next.append(list)
                continue
            }
            var kept = list
            kept.todos.removeAll { todo in
                guard let done = todo.completedAt, done <= cutoff else { return false }
                expired.append(contentsOf: todo.attachments)
                return true
            }
            next.append(kept)
            changed = true
        }

        if changed {
            withAnimation(.snappy(duration: 0.25)) { lists = next }
            scheduleSave()
            let urls = expired.map { url(for: $0) }
            Task { await Self.delete(urls) }
            Self.cleanupLogger.info("Deleted completed tasks older than \(interval.rawValue, privacy: .public) day(s)")
        }
        scheduleCleanup()
    }

    /// Recomputes when the next task expires and sleeps until then (at most an hour).
    /// Call after a task is completed or reopened. One task, replaced each time.
    func scheduleCleanup() {
        cleanupTask?.cancel()
        cleanupTask = nil

        let interval = CleanupInterval.current
        guard interval != .never else { return }

        var earliest: Date?
        for list in lists {
            for todo in list.todos {
                guard let done = todo.completedAt else { continue }
                if earliest == nil || done < earliest! { earliest = done }
            }
        }

        var wait = Self.maxCleanupSleep
        if let earliest {
            let due = earliest.addingTimeInterval(interval.seconds).timeIntervalSinceNow
            wait = min(wait, due)
        }
        // A little slack so the task is really expired when we wake up.
        wait = max(wait, 0) + 0.5

        cleanupTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(wait))
            guard !Task.isCancelled else { return }
            self?.runCleanup()
        }
    }

    private func stopCleanup() {
        cleanupTask?.cancel()
        cleanupTask = nil
    }

    @concurrent
    private nonisolated static func delete(_ urls: [URL]) async {
        for url in urls { try? FileManager.default.removeItem(at: url) }
    }

    // MARK: Orphan sweep

    /// Deletes files in the Attachments folder that no task references, e.g. left by a
    /// crash mid-copy or a quit inside the save debounce. Runs once at launch.
    func sweepOrphans() {
        // With no lists at all (fresh install, or an unreadable data file that was moved
        // aside) there is nothing to compare against, so keep every file.
        guard !lists.isEmpty else { return }
        let directory = attachmentsDirectory
        var referenced = Set<String>()
        for list in lists {
            for todo in list.todos {
                for attachment in todo.attachments {
                    referenced.insert(Self.url(for: attachment, in: directory).lastPathComponent.lowercased())
                }
            }
        }
        Task { await Self.sweep(directory, referenced: referenced) }
    }

    @concurrent
    private nonisolated static func sweep(_ directory: URL, referenced: Set<String>) async {
        let fm = FileManager.default
        let keys: [URLResourceKey] = [.isRegularFileKey, .isSymbolicLinkKey, .contentModificationDateKey,
                                      .creationDateKey, .addedToDirectoryDateKey]
        let files: [URL]
        do {
            files = try fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])
        } catch {
            cleanupLogger.error("Could not list Attachments: \(error.localizedDescription, privacy: .public)")
            return
        }

        let recent = Date.now.addingTimeInterval(-sweepGrace)
        let root = directory.standardizedFileURL.path
        var removed = 0
        for file in files {
            // Only direct children of the Attachments folder, only plain files.
            guard file.deletingLastPathComponent().standardizedFileURL.path == root,
                  !referenced.contains(file.lastPathComponent.lowercased()),
                  let values = try? file.resourceValues(forKeys: Set(keys)),
                  values.isRegularFile == true, values.isSymbolicLink != true else { continue }
            // Copying keeps the source's dates, so the time it landed here counts too.
            let newest = [values.contentModificationDate, values.creationDate, values.addedToDirectoryDate]
                .compactMap { $0 }.max() ?? .now
            guard newest < recent else { continue }
            do {
                try fm.removeItem(at: file)
                removed += 1
            } catch {
                cleanupLogger.error("Could not remove \(file.lastPathComponent, privacy: .public): \(error.localizedDescription, privacy: .public)")
            }
        }
        if removed > 0 { cleanupLogger.info("Removed \(removed, privacy: .public) orphaned attachment file(s)") }
    }
}
