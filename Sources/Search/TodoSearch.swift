import Foundation

nonisolated enum SearchScope: Hashable, Sendable { case list, all }

/// Just what a result row needs, so a hit doesn't drag a whole task along.
nonisolated struct SearchHit: Identifiable, Sendable {
    let listID: TodoList.ID
    let listName: String
    let listColor: ListColor
    let id: Todo.ID
    let title: String
    let isDone: Bool
}

/// The palette's matching, free of any view so it can be measured on its own.
nonisolated enum TodoSearch {
    static let maxHits = 50

    /// One linear pass over the tasks that stops at the 50th hit.
    static func hits(for needle: String, in lists: [TodoList],
                     scope: SearchScope, currentListID: TodoList.ID?) -> [SearchHit] {
        guard !needle.isEmpty else { return [] }
        let matcher = Matcher(needle)
        var result: [SearchHit] = []
        result.reserveCapacity(maxHits)
        for list in lists where scope == .all || list.id == currentListID {
            for todo in list.todos where matcher.matches(todo.title) {
                result.append(SearchHit(listID: list.id, listName: list.name, listColor: list.color,
                                        id: todo.id, title: todo.title, isDone: todo.isDone))
                if result.count == maxHits { return result }
            }
        }
        return result
    }

    /// `localizedStandardContains` (case, diacritic and width insensitive) costs about a
    /// microsecond a title, which adds up to ~55 ms over 50,000 tasks. When the needle and
    /// the title are both plain ASCII that match is just a case-insensitive byte search, so
    /// that is done directly; anything else takes the full locale-aware path.
    private struct Matcher {
        let needle: String
        /// The lowercased needle bytes, or nil when it has anything beyond ASCII.
        let ascii: [UInt8]?

        init(_ needle: String) {
            self.needle = needle
            let bytes = Array(needle.utf8)
            ascii = bytes.allSatisfy { $0 < 0x80 } ? bytes.map(Self.lower) : nil
        }

        func matches(_ title: String) -> Bool {
            if let ascii, let found = title.utf8.withContiguousStorageIfAvailable({ Self.contains($0, ascii) }),
               let result = found {
                return result
            }
            return title.localizedStandardContains(needle)
        }

        private static func lower(_ byte: UInt8) -> UInt8 {
            (byte >= 0x41 && byte <= 0x5A) ? byte | 0x20 : byte
        }

        /// nil when the title is not all ASCII, so the caller falls back.
        private static func contains(_ title: UnsafeBufferPointer<UInt8>, _ needle: [UInt8]) -> Bool? {
            for byte in title where byte >= 0x80 { return nil }
            guard needle.count <= title.count else { return false }
            let first = needle[0]
            for start in 0...(title.count - needle.count) where lower(title[start]) == first {
                var i = 1
                while i < needle.count, lower(title[start + i]) == needle[i] { i += 1 }
                if i == needle.count { return true }
            }
            return false
        }
    }
}
