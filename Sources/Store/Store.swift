import AppKit
import Foundation
import Observation
import SwiftUI
import UniformTypeIdentifiers

@Observable
final class Store {
    var lists: [TodoList]

    @ObservationIgnored let attachmentsDirectory: URL
    @ObservationIgnored private var saveTask: Task<Void, Never>?
    @ObservationIgnored private var lastWrite: Task<Bool, Never>?
    /// True between an edit and the write that saves it, so quitting never
    /// rewrites the file for nothing.
    @ObservationIgnored private var isDirty = false
    /// Bumped by every edit, so a finished write knows whether it saved the latest state.
    @ObservationIgnored private var revision = 0
    /// The one sleeping task that deletes expired completed tasks; see Cleanup.swift.
    @ObservationIgnored var cleanupTask: Task<Void, Never>?

    /// Loads the saved lists synchronously; the file is small.
    init() {
        Persistence.prepareDirectories()
        lists = Persistence.load()
        attachmentsDirectory = Persistence.attachmentsURL

        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.flush() }
        }

        sweepOrphans()
    }

    func index(of listID: TodoList.ID) -> Int? {
        lists.firstIndex { $0.id == listID }
    }

    func url(for attachment: Attachment) -> URL {
        Self.url(for: attachment, in: attachmentsDirectory)
    }

    /// Only a bare file name is used, so a hand-edited data file can never point
    /// outside the Attachments folder (and never at the folder itself).
    nonisolated static func url(for attachment: Attachment, in directory: URL) -> URL {
        var name = (attachment.fileName as NSString).lastPathComponent
        if name.isEmpty || name == "." || name == ".." { name = "invalid-\(attachment.id.uuidString)" }
        return directory.appending(path: name)
    }

    // MARK: Lists

    @discardableResult
    func addList(named name: String = "New List") -> TodoList.ID {
        let palette = ListColor.allCases.filter { $0 != .gray }
        let list = TodoList(name: name, color: palette[lists.count % palette.count])
        lists.append(list)
        scheduleSave()
        return list.id
    }

    func renameList(_ id: TodoList.ID, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let i = index(of: id), !trimmed.isEmpty else { return }
        lists[i].name = trimmed
        scheduleSave()
    }

    func setColor(_ color: ListColor, of id: TodoList.ID) {
        guard let i = index(of: id) else { return }
        lists[i].color = color
        scheduleSave()
    }

    func setSymbol(_ symbol: String, of id: TodoList.ID) {
        guard let i = index(of: id) else { return }
        lists[i].symbol = symbol
        scheduleSave()
    }

    func deleteList(_ id: TodoList.ID) {
        guard let i = index(of: id) else { return }
        for todo in lists[i].todos { removeFiles(of: todo) }
        lists.remove(at: i)
        scheduleSave()
    }

    func moveLists(from source: IndexSet, to destination: Int) {
        lists.move(fromOffsets: source, toOffset: destination)
        scheduleSave()
    }

    // MARK: Todos

    /// Adds the task right away; its files are copied in the background and show up when done.
    func addTodo(_ title: String, attachments urls: [URL] = [], to listID: TodoList.ID) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let i = index(of: listID), !trimmed.isEmpty else { return }
        let todo = Todo(title: trimmed)
        lists[i].todos.insert(todo, at: 0)
        scheduleSave()
        if !urls.isEmpty {
            Task { await attach(urls, to: todo.id, in: listID) }
        }
    }

    func update(_ todoID: Todo.ID, in listID: TodoList.ID, _ change: (inout Todo) -> Void) {
        guard let l = index(of: listID),
              let t = lists[l].todos.firstIndex(where: { $0.id == todoID }) else { return }
        let wasDone = lists[l].todos[t].completedAt
        change(&lists[l].todos[t])
        scheduleSave()
        if lists[l].todos[t].completedAt != wasDone { scheduleCleanup() }
    }

    func toggle(_ todoID: Todo.ID, in listID: TodoList.ID) {
        update(todoID, in: listID) { $0.completedAt = $0.isDone ? nil : .now }
    }

    func deleteTodos(_ ids: Set<Todo.ID>, in listID: TodoList.ID) {
        guard let l = index(of: listID), !ids.isEmpty else { return }
        for todo in lists[l].todos where ids.contains(todo.id) { removeFiles(of: todo) }
        lists[l].todos.removeAll { ids.contains($0.id) }
        scheduleSave()
    }

    /// Moves todos inside a filtered view. The visible items are reordered and put
    /// back into the slots they already occupied, so hidden items keep their place.
    func moveTodos(visible: [Todo.ID], from source: IndexSet, to destination: Int, in listID: TodoList.ID) {
        guard let l = index(of: listID) else { return }
        var reordered = visible
        reordered.move(fromOffsets: source, toOffset: destination)

        let visibleSet = Set(visible)
        let byID = Dictionary(lists[l].todos.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var queue = reordered.makeIterator()
        lists[l].todos = lists[l].todos.map { todo in
            guard visibleSet.contains(todo.id), let next = queue.next(), let moved = byID[next] else { return todo }
            return moved
        }
        scheduleSave()
    }

    // MARK: Attachments

    /// Images and videos are the only files a task can hold.
    nonisolated static func mediaKind(of url: URL) -> Attachment.Kind? {
        // Local files only: a link dragged from a browser is not something we can copy.
        guard url.isFileURL, !url.hasDirectoryPath,
              let type = UTType(filenameExtension: url.pathExtension) else { return nil }
        if type.conforms(to: .image) { return .image }
        if type.conforms(to: .movie) || type.conforms(to: .video) { return .video }
        return nil
    }

    /// Copies the files into the Attachments folder off the main actor, then adds them to
    /// the task. Files are never referenced in place.
    func attach(_ urls: [URL], to todoID: Todo.ID, in listID: TodoList.ID) async {
        let added = await Self.copyIntoAttachments(urls, to: attachmentsDirectory)
        guard !added.isEmpty else { return }
        guard let l = index(of: listID), lists[l].todos.contains(where: { $0.id == todoID }) else {
            // The task went away while the copy ran.
            for attachment in added { try? FileManager.default.removeItem(at: url(for: attachment)) }
            return
        }
        withAnimation(.snappy(duration: 0.25)) {
            update(todoID, in: listID) { $0.attachments.append(contentsOf: added) }
        }
    }

    func removeAttachment(_ attachment: Attachment, from todoID: Todo.ID, in listID: TodoList.ID) {
        try? FileManager.default.removeItem(at: url(for: attachment))
        update(todoID, in: listID) { $0.attachments.removeAll { $0.id == attachment.id } }
    }

    @concurrent
    private nonisolated static func copyIntoAttachments(_ urls: [URL], to directory: URL) async -> [Attachment] {
        var added: [Attachment] = []
        for url in urls {
            guard let kind = mediaKind(of: url) else { continue }
            let accessing = url.startAccessingSecurityScopedResource()
            defer { if accessing { url.stopAccessingSecurityScopedResource() } }

            let name = "\(UUID().uuidString).\(url.pathExtension.lowercased())"
            do {
                try FileManager.default.copyItem(at: url, to: directory.appending(path: name))
                added.append(Attachment(fileName: name, kind: kind))
            } catch {
                Persistence.logger.error("Could not copy \(url.lastPathComponent, privacy: .public): \(error.localizedDescription, privacy: .public)")
            }
        }
        return added
    }

    // MARK: Saving

    /// Waits for a quiet moment (0.4 s), then encodes and writes off the main actor.
    /// Writes are chained so an older snapshot can never land after a newer one.
    func scheduleSave() {
        isDirty = true
        revision += 1
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled, let self else { return }
            // `lists` is a value: the snapshot costs nothing and later edits don't touch it.
            let snapshot = lists
            let saved = revision
            let previous = lastWrite
            let write = Task {
                _ = await previous?.value
                guard !Task.isCancelled else { return false }
                return await Persistence.save(snapshot, revision: saved)
            }
            lastWrite = write
            let landed = await write.value
            // Stays dirty until the newest edit is really on disk, so quitting still writes it.
            if landed, revision == saved { isDirty = false }
        }
    }

    /// Writes right now, for quitting. Drops any pending debounced save.
    func flush() {
        saveTask?.cancel()
        saveTask = nil
        lastWrite?.cancel()
        guard isDirty else { return }
        do {
            isDirty = !Persistence.writeSync(try Persistence.encode(lists), revision: revision)
        } catch {
            Persistence.logger.error("Could not encode lists: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func removeFiles(of todo: Todo) {
        for attachment in todo.attachments {
            try? FileManager.default.removeItem(at: url(for: attachment))
        }
    }
}
