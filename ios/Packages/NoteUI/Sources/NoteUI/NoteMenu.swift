import NoteCore
import SwiftUI

extension View {
    func noteMenu(
        for id: NoteID, notes: NotesModel, onDelete: @escaping () async throws -> Void
    ) -> some View {
        modifier(NoteMenu(id: id, notes: notes, onDelete: onDelete))
    }
}

private struct NoteMenu: ViewModifier {
    let id: NoteID
    let notes: NotesModel
    let onDelete: () async throws -> Void
    @Environment(StoreTrouble.self) private var trouble

    func body(content: Content) -> some View {
        content.contextMenu {
            Button("Rename", systemImage: "pencil") {
                trouble.startTap(.opening) { try await notes.startRenaming(id) }
            }
            .accessibilityIdentifier(AccessibilityID.notesRename)
            Button("Move to drawer", systemImage: "cabinet") {
                trouble.startTap(.opening) { try await notes.startMoving(id) }
            }
            .accessibilityIdentifier(AccessibilityID.notesMove)
            Button("Delete", systemImage: "trash") {
                trouble.startTap(.changing, onDelete)
            }
            .accessibilityIdentifier(AccessibilityID.notesDelete)
        }
    }
}
