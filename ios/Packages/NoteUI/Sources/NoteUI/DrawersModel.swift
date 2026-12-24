import Foundation
import NoteCore
import Observation

@Observable
final class DrawersModel {
    static let restoredDuration: Duration = .seconds(3)

    private(set) var unsortedCount = StoreRead<Int>.reading
    var restoredBubble: Showing<NoteSummary.Kind> {
        bubble.showing
    }

    private let changes: ChangeQueue
    private var trashWithExpired = StoreRead<[TrashedNoteSummary]>.reading
    private let bubble = FadingValue<NoteSummary.Kind>(lasting: DrawersModel.restoredDuration)
    private var restoredWhileTheSheetIsUp = RestoredWhileTheSheetIsUp.nothing

    init(changes: ChangeQueue) {
        self.changes = changes
    }

    func followUnsortedCount() async throws {
        for try await count in changes.savedNoteCounts() {
            unsortedCount = .read(count)
        }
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

private enum RestoredWhileTheSheetIsUp {
    case nothing
    case restored(NoteSummary.Kind)
}
