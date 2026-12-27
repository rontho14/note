import Foundation
import NoteCore
import Observation

@Observable
final class DrawersModel {
    static let restoredDuration: Duration = .seconds(3)

    private(set) var naming = DrawerNaming.nothing
    var typedName = ""
    var drawers: StoreRead<DrawerList> {
        switch naming {
        case .nothing: stored
        case .typing(let id): stored.map { $0.naming(id, typedName) }
        case .storing(let id, let name): stored.map { $0.naming(id, name) }
        }
    }
    var restoredBubble: Showing<NoteSummary.Kind> {
        bubble.showing
    }

    private let changes: ChangeQueue
    private var stored = StoreRead<DrawerList>.reading
    private var trashWithExpired = StoreRead<[TrashedNoteSummary]>.reading
    private let bubble = FadingValue<NoteSummary.Kind>(lasting: DrawersModel.restoredDuration)
    private var restoredWhileTheSheetIsUp = RestoredWhileTheSheetIsUp.nothing

    init(changes: ChangeQueue) {
        self.changes = changes
    }

    func followDrawers() async throws {
        for try await list in changes.drawerLists() {
            stored = .read(list)
            if case .storing(let id, let name) = naming,
                list.drawers.contains(where: { $0.id == id && $0.name == name })
            {
                naming = .nothing
            }
        }
    }

    func startAdding() async throws {
        try await startNaming(DrawerID(rawValue: UUID()), from: "")
    }

    func startRenaming(_ drawer: DrawerSummary) async throws {
        try await startNaming(drawer.id, from: drawer.name)
    }

    @discardableResult func finishNaming(_ id: DrawerID) async throws -> DrawerNamed {
        naming == .typing(id) ? try await finishNaming() : .nothing
    }

    func delete(_ id: DrawerID) async throws {
        try await changes.run { try await $0.deleteDrawer(id: id) }
    }

    @discardableResult func finishNaming() async throws -> DrawerNamed {
        let id: DrawerID
        switch naming {
        case .nothing: return .nothing
        case .storing(let stored, _): return .drawer(stored)
        case .typing(let typed): id = typed
        }
        let name = typedName
        guard !Note.isEmpty(name) else {
            naming = .nothing
            return .nothing
        }
        naming = .storing(id, name: name)
        do {
            try await changes.run { try await $0.nameDrawer(id: id, name: name) }
        } catch {
            naming = .typing(id)
            throw error
        }
        return .drawer(id)
    }

    private func startNaming(_ id: DrawerID, from name: String) async throws {
        if case .storing = naming {
            return
        }
        try await finishNaming()
        typedName = name
        naming = .typing(id)
    }

    func followTrash() async throws {
        for try await trashed in changes.trashSummaries() {
            trashWithExpired = .read(trashed)
        }
    }

    func trash(listedAt now: Date) -> StoreRead<[TrashedNoteSummary]> {
        trashWithExpired.map { $0.filter { !TrashExpiry.isExpired(trashedAt: $0.trashedAt, now: now) } }
    }

    func restore(_ note: TrashedNoteSummary) async throws {
        restoredWhileTheSheetIsUp = .restored(note.summary.kind)
        do {
            try await changes.run { try await $0.restoreFromTrash(id: note.id) }
        } catch {
            restoredWhileTheSheetIsUp = .nothing
            throw error
        }
    }

    func showRestoredBubble() {
        if case .restored(let kind) = restoredWhileTheSheetIsUp {
            bubble.show(kind)
            restoredWhileTheSheetIsUp = .nothing
        }
    }

    func purgeExpired(now: Date) async throws {
        try await changes.run { try await $0.purgeTrash(trashedBefore: TrashExpiry.cutoff(now: now)) }
    }
}

enum DrawerNaming: Equatable {
    case nothing
    case typing(DrawerID)
    case storing(DrawerID, name: String)
}

enum DrawerNamed: Equatable {
    case nothing
    case drawer(DrawerID)
}

private enum RestoredWhileTheSheetIsUp {
    case nothing
    case restored(NoteSummary.Kind)
}
