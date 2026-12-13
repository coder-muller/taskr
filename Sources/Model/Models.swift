import Foundation
import SwiftUI

nonisolated struct Attachment: Identifiable, Hashable, Codable, Sendable {
    nonisolated enum Kind: String, Codable, Sendable { case image, video }

    var id = UUID()
    var fileName: String
    var kind: Kind
}

nonisolated struct Todo: Identifiable, Hashable, Codable, Sendable {
    var id = UUID()
    var title: String
    var completedAt: Date?
    var attachments: [Attachment] = []

    var isDone: Bool { completedAt != nil }

    init(id: UUID = UUID(), title: String, completedAt: Date? = nil, attachments: [Attachment] = []) {
        self.id = id
        self.title = title
        self.completedAt = completedAt
        self.attachments = attachments
    }

    /// Like `TodoList`: a task saved without attachments (or with a hand-edited file) still loads.
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        completedAt = try c.decodeIfPresent(Date.self, forKey: .completedAt)
        attachments = try c.decodeIfPresent([Attachment].self, forKey: .attachments) ?? []
    }
}

nonisolated enum TodoFilter: String, CaseIterable, Identifiable, Sendable {
    case all, open, done
    var id: Self { self }

    var title: String {
        switch self {
        case .all: "All"
        case .open: "Open"
        case .done: "Done"
        }
    }

    func includes(_ todo: Todo) -> Bool {
        switch self {
        case .all: true
        case .open: !todo.isDone
        case .done: todo.isDone
        }
    }
}

nonisolated struct TodoList: Identifiable, Hashable, Codable, Sendable {
    var id = UUID()
    var name: String
    var color: ListColor = .blue
    /// SF Symbol name, drawn inside the list's colored circle.
    var symbol: String = ListSymbol.default
    var todos: [Todo] = []

    var doneCount: Int { todos.count { $0.isDone } }

    var openCount: Int { todos.count { !$0.isDone } }

    init(id: UUID = UUID(), name: String, color: ListColor = .blue,
         symbol: String = ListSymbol.default, todos: [Todo] = []) {
        self.id = id
        self.name = name
        self.color = color
        self.symbol = symbol
        self.todos = todos
    }

    /// Fields added after version 1 shipped fall back to defaults, so older files still load.
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        color = try c.decodeIfPresent(ListColor.self, forKey: .color) ?? .blue
        symbol = try c.decodeIfPresent(String.self, forKey: .symbol) ?? ListSymbol.default
        todos = try c.decodeIfPresent([Todo].self, forKey: .todos) ?? []
    }
}

nonisolated enum ListColor: String, CaseIterable, Identifiable, Codable, Hashable, Sendable {
    case blue, purple, pink, red, orange, yellow, green, teal, gray
    var id: Self { self }

    var title: String { rawValue.capitalized }

    @MainActor
    var color: Color {
        switch self {
        case .blue: Theme.accent
        case .purple: .purple
        case .pink: .pink
        case .red: .red
        case .orange: .orange
        case .yellow: .yellow
        case .green: .green
        case .teal: .teal
        case .gray: .gray
        }
    }
}

/// The SF Symbols a list can wear. Names are stored in the file, so keep them stable.
nonisolated enum ListSymbol {
    static let `default` = "list.bullet"

    static let all: [String] = [
        "list.bullet", "checklist", "star.fill", "heart.fill", "house.fill", "briefcase.fill",
        "cart.fill", "book.fill", "graduationcap.fill", "dumbbell.fill", "airplane", "car.fill",
        "gift.fill", "lightbulb.fill", "hammer.fill", "paintbrush.fill", "music.note", "camera.fill",
        "gamecontroller.fill", "leaf.fill", "pawprint.fill", "fork.knife", "cup.and.saucer.fill",
        "creditcard.fill", "chart.bar.fill", "laptopcomputer", "person.2.fill", "calendar",
        "flag.fill", "bolt.fill",
    ]
}

/// How long a completed task stays before it clears itself out. Raw values are days.
nonisolated enum CleanupInterval: Int, CaseIterable, Identifiable, Sendable {
    case never = 0
    case day = 1
    case week = 7
    case month = 30
    var id: Self { self }

    var title: String {
        switch self {
        case .never: "Never"
        case .day: "After 1 day"
        case .week: "After 7 days"
        case .month: "After 30 days"
        }
    }
}
