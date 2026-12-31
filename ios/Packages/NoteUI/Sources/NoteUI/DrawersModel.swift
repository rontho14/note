import Foundation
import NoteCore
import Observation

@Observable
final class DrawersModel {
    static let restoredDuration: Duration = .seconds(3)
    static let firstNotesRead = 100

    private(set) var naming = DrawerNaming.nothing
    var typedName = ""
    private(set) var drag = DrawerDrag.nothing
    var drawers: StoreRead<DrawerList> {
        switch drag {
        case .nothing: named
        case .over(let id, let place), .storing(let id, let place): named.map { $0.moving(id, to: place) }
        }
    }
    var notesToRead: [NoteDrawer: Int] {
        Dictionary(uniqueKeysWithValues: tappedOpen.map { ($0.drawer, $0.notesToRead) })
    }
    var openDrawers: Set<NoteDrawer> {
        Set(newestNotes.keys).intersection(notesToRead.keys)
    }
    var drawerForANewNote: NoteDrawer {
        guard case .read(let list) = stored else {
            return .unsorted
        }
        return tappedOpen.last { list.holds($0.drawer) }?.drawer ?? .unsorted
    }
    var restoredBubble: Showing<NoteSummary.Kind> {
        bubble.showing
    }

    private let changes: ChangeQueue
    private var stored = StoreRead<DrawerList>.reading
    private var tappedOpen: [TappedOpen] = []
    private var newestNotes: [NoteDrawer: [NoteSummary]] = [:]
    private var trashWithExpired = StoreRead<[TrashedNoteSummary]>.reading
    private let bubble = FadingValue<NoteSummary.Kind>(lasting: DrawersModel.restoredDuration)
    private var restoredWhileTheSheetIsUp = RestoredWhileTheSheetIsUp.nothing

    private var named: StoreRead<DrawerList> {
        switch naming {
        case .nothing: stored
        case .typing(let id): stored.map { $0.naming(id, typedName) }
        case .storing(let id, let name): stored.map { $0.naming(id, name) }
        }
    }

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
            if case .storing(let id, let place) = drag, list.moving(id, to: place) == list {
                drag = .nothing
            }
        }
    }

    func openOrClose(_ drawer: NoteDrawer) {
        if let open = tappedOpen.firstIndex(where: { $0.drawer == drawer }) {
            tappedOpen.remove(at: open)
        } else {
            tappedOpen.append(TappedOpen(drawer: drawer, notesToRead: Self.firstNotesRead))
        }
    }

    func contents(of drawer: NoteDrawer) -> DrawerContents {
        if notesToRead.keys.contains(drawer), let notes = newestNotes[drawer] { .shown(notes) } else { .hidden }
    }

    func followOpenDrawers() async throws {
        let followed = notesToRead
        for try await notes in changes.newestNotes(in: followed) {
            guard followed == notesToRead else {
                return
            }
            newestNotes = notes
        }
    }

    func readFurtherIfNeeded(in drawer: NoteDrawer, shownTo index: Int) {
        guard let open = tappedOpen.firstIndex(where: { $0.drawer == drawer }),
            case let limit = tappedOpen[open].notesToRead, newestNotes[drawer]?.count == limit, index >= limit / 2
        else {
            return
        }
        tappedOpen[open].notesToRead = limit * 2
    }

    func moveToTrash(_ id: NoteID, now: Date) async throws {
        try await changes.run { try await $0.moveToTrash(id: id, now: now) }
    }

    func isDragged(_ drawer: NoteDrawer) -> Bool {
        if case .over(let id, _) = drag { drawer == .drawer(id) } else { false }
    }

    func drag(_ id: DrawerID, over place: Int) {
        tappedOpen = []
        drag = .over(id, place: place)
    }

    func dragOut() {
        if case .over = drag {
            drag = .nothing
        }
    }

    func drop() async throws {
        if case .over(let id, let place) = drag {
            try await move(id, to: place)
        }
    }

    func move(_ id: DrawerID, to place: Int) async throws {
        guard case .read(let list) = named, case let moved = list.moving(id, to: place), moved != list else {
            drag = .nothing
            return
        }
        drag = .storing(id, place: place)
        do {
            try await changes.run { try await $0.orderDrawers(moved.drawers.map(\.id)) }
        } catch {
            drag = .nothing
            throw error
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

enum DrawerDrag: Equatable {
    case nothing
    case over(DrawerID, place: Int)
    case storing(DrawerID, place: Int)
}

enum DrawerContents: Equatable {
    case hidden
    case shown([NoteSummary])
}

enum DrawerNamed: Equatable {
    case nothing
    case drawer(DrawerID)
}

private struct TappedOpen {
    let drawer: NoteDrawer
    var notesToRead: Int
}

private enum RestoredWhileTheSheetIsUp {
    case nothing
    case restored(NoteSummary.Kind)
}
