import SwiftUI

struct TodoListView: View {
    @Environment(Store.self) private var store
    let listID: TodoList.ID
    /// A task the search palette asked to show; cleared once it has been revealed.
    @Binding var reveal: Todo.ID?

    @State private var filter: TodoFilter = .all
    @State private var selection = Set<Todo.ID>()
    /// Tasks just checked while the Open filter is on stay visible for a moment,
    /// so the check mark lands before the row leaves.
    @State private var lingering = Set<Todo.ID>()
    /// Files dropped on the panel but not on a task, waiting in the composer.
    @State private var pending: [URL] = []
    @State private var dropTargeted = false
    /// The task whose row is tinted for a moment after search opened it.
    @State private var flashing: Todo.ID?

    var body: some View {
        let list = store.index(of: listID).map { store.lists[$0] }
        let visible = list.map { list in
            list.todos.filter { filter.includes($0) || lingering.contains($0.id) }
        } ?? []
        let color = list?.color.color ?? Theme.accent

        VStack(spacing: 0) {
            if let list {
                let done = list.doneCount
                ListHeader(name: list.name, color: color, done: done,
                           total: list.todos.count, filter: $filter)
            }

            Group {
                if visible.isEmpty {
                    emptyState
                } else {
                    todoList(visible, color: color)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            ComposerView(accent: color, pending: $pending, dropTargeted: dropTargeted) { title, files in
                // A new task is open, so the Done filter would hide it; show everything instead.
                if filter == .done { filter = .all }
                withAnimation(.snappy(duration: 0.25)) { store.addTodo(title, attachments: files, to: listID) }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 16)
        }
        .dropDestination(for: URL.self) { urls, _ in
            var seen = Set(pending)
            let media = urls.filter { Store.mediaKind(of: $0) != nil && seen.insert($0).inserted }
            guard !media.isEmpty else { return false }
            withAnimation(.snappy(duration: 0.25)) { pending.append(contentsOf: media) }
            NotificationCenter.default.post(name: .focusComposer, object: nil)
            return true
        } isTargeted: { dropTargeted = $0 }
        .tint(color)
        .onChange(of: reveal, initial: true) { showRevealedTask() }
    }

    private func todoList(_ visible: [Todo], color: Color) -> some View {
        let ids = visible.map(\.id)
        return ScrollViewReader { proxy in
        List(selection: $selection) {
            ForEach(visible) { todo in
                TodoRow(todo: todo, color: color,
                        onToggle: { toggle(todo.id, isDone: todo.isDone) },
                        onRename: { title in store.update(todo.id, in: listID) { $0.title = title } },
                        onDelete: {
                            withAnimation(.snappy(duration: 0.2)) { store.deleteTodos([todo.id], in: listID) }
                        },
                        attachmentsDirectory: store.attachmentsDirectory,
                        onAttach: { urls in Task { await store.attach(urls, to: todo.id, in: listID) } },
                        onRemoveAttachment: { attachment in
                            withAnimation(.snappy(duration: 0.2)) {
                                store.removeAttachment(attachment, from: todo.id, in: listID)
                            }
                        })
                    .equatable()
                    .background {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(.tint.opacity(flashing == todo.id ? 0.16 : 0))
                            .animation(.easeOut(duration: flashing == todo.id ? 0.15 : 0.8), value: flashing)
                    }
                    .tag(todo.id)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 2, leading: 12, bottom: 2, trailing: 12))
                    .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: -6)),
                                            removal: .opacity))
            }
            .onMove { source, destination in
                store.moveTodos(visible: ids, from: source, to: destination, in: listID)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .contentMargins(.horizontal, 8, for: .scrollContent)
        .animation(.snappy(duration: 0.25), value: ids)
        .onDeleteCommand {
            // Only what's on screen: a filter may be hiding selected tasks.
            let doomed = selection.intersection(ids)
            withAnimation(.snappy(duration: 0.2)) { store.deleteTodos(doomed, in: listID) }
            selection.removeAll()
        }
        .onChange(of: ids) { _, visibleIDs in selection.formIntersection(visibleIDs) }
        // Also on `ids`: the filter switch below makes the task visible a pass later.
        .onChange(of: ids, initial: true) { revealIfVisible(ids, proxy) }
        .onChange(of: reveal) { revealIfVisible(ids, proxy) }
        }
    }

    /// A revealed task hidden by the filter brings the filter back to All first.
    private func showRevealedTask() {
        guard let id = reveal, filter != .all,
              let l = store.index(of: listID),
              let todo = store.lists[l].todos.first(where: { $0.id == id }),
              !filter.includes(todo), !lingering.contains(id) else { return }
        filter = .all
    }

    private func revealIfVisible(_ ids: [Todo.ID], _ proxy: ScrollViewProxy) {
        guard let id = reveal, ids.contains(id) else { return }
        reveal = nil
        selection = [id]
        flashing = id
        // The row may have been created in this very pass; scroll once it is laid out.
        Task {
            proxy.scrollTo(id, anchor: .center)
            try? await Task.sleep(for: .milliseconds(900))
            if flashing == id { flashing = nil }
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        switch filter {
        case .all:
            EmptyState(symbol: "checklist", title: "No tasks yet",
                       message: "Type a task below and press Return.")
        case .open:
            EmptyState(symbol: "checkmark.circle", title: "All done",
                       message: "Nothing left to do in this list.")
        case .done:
            EmptyState(symbol: "circle.dashed", title: "Nothing completed yet",
                       message: "Tasks you check off show up here.")
        }
    }

    private func toggle(_ id: Todo.ID, isDone: Bool) {
        if !isDone {
            if filter == .open {
                lingering.insert(id)
                Task {
                    try? await Task.sleep(for: .milliseconds(700))
                    lingering.remove(id)
                }
            }
            NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
        }
        withAnimation(.snappy(duration: 0.25)) {
            store.toggle(id, in: listID)
        }
    }
}

private struct ListHeader: View {
    let name: String
    let color: Color
    let done: Int
    let total: Int
    @Binding var filter: TodoFilter

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            ProgressRing(done: done, total: total, color: color)

            VStack(alignment: .leading, spacing: 1) {
                Text(name)
                    .scaledFont(24, weight: .bold)
                    .tracking(-0.4)
                    .lineLimit(1)
                Text(subtitle)
                    .scaledFont(12)
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
                    .animation(.snappy, value: done)
            }

            Spacer(minLength: 12)

            Picker("Show", selection: $filter) {
                ForEach(TodoFilter.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
        }
        .padding(.horizontal, 28)
        .padding(.top, 22)
        .padding(.bottom, 14)
    }

    private var subtitle: String {
        let open = total - done
        if total == 0 { return "No tasks" }
        if open == 0 { return "All done" }
        return "\(open) open · \(done) done"
    }
}
