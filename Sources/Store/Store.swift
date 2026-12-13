import AppKit
import Foundation
import Observation

@Observable
final class Store {
    var lists: [TodoList]

    @ObservationIgnored let attachmentsDirectory: URL
    @ObservationIgnored private var saveTask: Task<Void, Never>?
    @ObservationIgnored private var lastWrite: Task<Void, Never>?
    /// True between an edit and the write that saves it, so quitting never
    /// rewrites the file for nothing.
    @ObservationIgnored private var isDirty = false

    /// Loads the saved lists synchronously; the file is small.
    init() {
        Persistence.prepareDirectories()
        lists = Persistence.load()
        attachmentsDirectory = Persistence.attachmentsURL

        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.flush() }
        }
    }

    func index(of listID: TodoList.ID) -> Int? {
        lists.firstIndex { $0.id == listID }
    }

    /// Only the bare file name is used, so a hand-edited data file can't point outside the folder.
    func url(for attachment: Attachment) -> URL {
        attachmentsDirectory.appending(path: (attachment.fileName as NSString).lastPathComponent)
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

    func addTodo(_ title: String, to listID: TodoList.ID) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let i = index(of: listID), !trimmed.isEmpty else { return }
        lists[i].todos.insert(Todo(title: trimmed), at: 0)
        scheduleSave()
    }

    func update(_ todoID: Todo.ID, in listID: TodoList.ID, _ change: (inout Todo) -> Void) {
        guard let l = index(of: listID),
              let t = lists[l].todos.firstIndex(where: { $0.id == todoID }) else { return }
        change(&lists[l].todos[t])
        scheduleSave()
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

    // MARK: Saving

    /// Waits for a quiet moment (0.4 s), encodes on the main actor, then writes off it.
    /// Writes are chained so an older snapshot can never land after a newer one.
    private func scheduleSave() {
        isDirty = true
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled, let self else { return }
            isDirty = false
            let data: Data
            do {
                data = try Persistence.encode(lists)
            } catch {
                Persistence.logger.error("Could not encode lists: \(error.localizedDescription, privacy: .public)")
                return
            }
            let previous = lastWrite
            let write = Task {
                await previous?.value
                await Persistence.write(data)
            }
            lastWrite = write
            await write.value
        }
    }

    /// Writes right now, for quitting. Drops any pending debounced save.
    func flush() {
        saveTask?.cancel()
        saveTask = nil
        guard isDirty else { return }
        isDirty = false
        do {
            Persistence.writeSync(try Persistence.encode(lists))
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
