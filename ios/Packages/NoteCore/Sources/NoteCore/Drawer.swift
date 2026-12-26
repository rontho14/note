public import Foundation

public struct DrawerID: Hashable, Sendable {
    public let rawValue: UUID

    public init(rawValue: UUID) {
        self.rawValue = rawValue
    }
}

public enum NoteDrawer: Sendable, Equatable {
    case unsorted
    case drawer(DrawerID)
}

public enum DrawerLabel: Sendable, Equatable {
    case unsorted
    case named(String)
}

public struct DrawerSummary: Sendable, Equatable, Identifiable {
    public let id: DrawerID
    public let name: String
    public let savedNoteCount: Int

    public init(id: DrawerID, name: String, savedNoteCount: Int) {
        self.id = id
        self.name = name
        self.savedNoteCount = savedNoteCount
    }
}

public struct DrawerList: Sendable, Equatable {
    public let unsortedCount: Int
    public let drawers: [DrawerSummary]

    public init(unsortedCount: Int, drawers: [DrawerSummary]) {
        self.unsortedCount = unsortedCount
        self.drawers = drawers
    }

    public func naming(_ id: DrawerID, _ name: String) -> DrawerList {
        guard drawers.contains(where: { $0.id == id }) else {
            return DrawerList(
                unsortedCount: unsortedCount, drawers: drawers + [DrawerSummary(id: id, name: name, savedNoteCount: 0)])
        }
        return DrawerList(
            unsortedCount: unsortedCount,
            drawers: drawers.map {
                $0.id == id ? DrawerSummary(id: id, name: name, savedNoteCount: $0.savedNoteCount) : $0
            })
    }
}
