import Foundation
import NoteCore
import SwiftUI
import UniformTypeIdentifiers

enum Lifted {
    case drawer(DrawerID)
    case note(NoteID)
}

extension View {
    func liftsDrawer(_ drawer: DrawerSummary) -> some View {
        lifts(drawer.id.rawValue, as: .drawer) {
            Text(drawer.name)
                .drawerName()
                .liftedCard(height: Layout.drawerHeight, widest: Layout.widestDrawer)
        }
    }

    func liftsNote(_ note: NoteSummary) -> some View {
        lifts(note.id.rawValue, as: .note) {
            NoteMainLine(summary: note, type: .inADrawer)
                .liftedCard(height: Layout.noteHeight, widest: Layout.widestNote)
        }
    }

    func takesWhatIsLifted(
        onDrag: @escaping (Lifted, CGPoint) -> DropOperation, onExit: @escaping () -> Void,
        onDrop: @escaping (Lifted) -> Void
    ) -> some View {
        self.onDrop(of: [.drawer, .note], delegate: LiftedDrop(onDrag: onDrag, onExit: onExit, onDrop: onDrop))
    }

    private func lifts(_ id: UUID, as type: UTType, @ViewBuilder card: () -> some View) -> some View {
        onDrag({ NSItemProvider(lifting: id, as: type) }, preview: card)
    }

    private func liftedCard(height: CGFloat, widest: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: Layout.corner)
        return
            lineLimit(1)
            .padding(.horizontal, Layout.side)
            .frame(height: height)
            .frame(maxWidth: widest)
            .fixedSize(horizontal: false, vertical: true)
            .background(Palette.surface, in: shape)
            .contentShape(.dragPreview, shape)
    }
}

private struct LiftedDrop: DropDelegate {
    let onDrag: (Lifted, CGPoint) -> DropOperation
    let onExit: () -> Void
    let onDrop: (Lifted) -> Void

    func dropUpdated(info: DropInfo) -> DropProposal? {
        info.lifted.map { DropProposal(operation: onDrag($0, info.location)) }
    }

    func dropExited(info: DropInfo) {
        onExit()
    }

    func performDrop(info: DropInfo) -> Bool {
        guard let lifted = info.lifted else {
            return false
        }
        onDrop(lifted)
        return true
    }
}

extension DropInfo {
    fileprivate var lifted: Lifted? {
        if let id = id(of: .drawer) {
            .drawer(DrawerID(rawValue: id))
        } else if let id = id(of: .note) {
            .note(NoteID(rawValue: id))
        } else {
            nil
        }
    }

    private func id(of type: UTType) -> UUID? {
        itemProviders(for: [type]).first?.suggestedName.flatMap(UUID.init(uuidString:))
    }
}

extension NSItemProvider {
    fileprivate convenience init(lifting id: UUID, as type: UTType) {
        self.init()
        suggestedName = id.uuidString
        registerDataRepresentation(for: type, visibility: .ownProcess) { load in
            load(Data(), nil)
            return nil
        }
    }
}

extension UTType {
    fileprivate static let drawer = UTType(exportedAs: "com.rontho14.note.drawer")
    fileprivate static let note = UTType(exportedAs: "com.rontho14.note.note")
}

private enum Layout {
    static let side: CGFloat = 14
    static let corner: CGFloat = 8
    static let drawerHeight: CGFloat = 62
    static let widestDrawer: CGFloat = 320
    static let noteHeight: CGFloat = 44
    static let widestNote: CGFloat = 226
}
