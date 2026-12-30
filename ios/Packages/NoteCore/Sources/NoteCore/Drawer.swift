public import Foundation

public struct DrawerID: Hashable, Sendable {
    public let rawValue: UUID

    public init(rawValue: UUID) {
        self.rawValue = rawValue
    }
}

public enum NoteDrawer: Hashable, Sendable {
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
    public let noteCount: Int

    public init(id: DrawerID, name: String, noteCount: Int) {
        self.id = id
        self.name = name
        self.noteCount = noteCount
    }
}

public struct DrawerList: Sendable, Equatable {
    public let unsortedCount: Int
    public let drawers: [DrawerSummary]

    public init(unsortedCount: Int, drawers: [DrawerSummary]) {
        self.unsortedCount = unsortedCount
        self.drawers = drawers
    }

    public func holds(_ drawer: NoteDrawer) -> Bool {
        switch drawer {
        case .unsorted: true
        case .drawer(let id): drawers.contains { $0.id == id }
        }
    }

    public func naming(_ id: DrawerID, _ name: String) -> DrawerList {
        guard drawers.contains(where: { $0.id == id }) else {
            return DrawerList(
                unsortedCount: unsortedCount, drawers: drawers + [DrawerSummary(id: id, name: name, noteCount: 0)])
        }
        return DrawerList(
            unsortedCount: unsortedCount,
            drawers: drawers.map {
                $0.id == id ? DrawerSummary(id: id, name: name, noteCount: $0.noteCount) : $0
            })
    }

    public func moving(_ id: DrawerID, to place: Int) -> DrawerList {
        guard let current = drawers.firstIndex(where: { $0.id == id }) else {
            return self
        }
        var moved = drawers
        let drawer = moved.remove(at: current)
        moved.insert(drawer, at: min(max(place, 0), moved.count))
        return DrawerList(unsortedCount: unsortedCount, drawers: moved)
    }
}
