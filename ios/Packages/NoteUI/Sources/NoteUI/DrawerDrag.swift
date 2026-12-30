import Foundation
import NoteCore
import SwiftUI
import UniformTypeIdentifiers

extension View {
    func liftsDrawer(_ drawer: DrawerSummary) -> some View {
        onDrag {
            NSItemProvider(lifting: drawer.id)
        } preview: {
            LiftedDrawer(name: drawer.name)
        }
    }

    func takesDraggedDrawers(
        onDrag: @escaping (DrawerID, Int) -> Void, onExit: @escaping () -> Void, onDrop: @escaping () -> Void
    ) -> some View {
        self.onDrop(of: [.drawer], delegate: DrawerDrop(onDrag: onDrag, onExit: onExit, onDrop: onDrop))
    }
}

private struct DrawerDrop: DropDelegate {
    let onDrag: (DrawerID, Int) -> Void
    let onExit: () -> Void
    let onDrop: () -> Void

    func dropEntered(info: DropInfo) {
        drag(info)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        drag(info)
        return DropProposal(operation: .move)
    }

    func dropExited(info: DropInfo) {
        onExit()
    }

    func performDrop(info: DropInfo) -> Bool {
        onDrop()
        return true
    }

    private func drag(_ info: DropInfo) {
        if let id = info.itemProviders(for: [.drawer]).first?.liftedDrawer {
            onDrag(id, place(under: info.location))
        }
    }

    private func place(under finger: CGPoint) -> Int {
        let row = Int((finger.y - ListLayout.contentTop) / DrawerRowHeight.onTheScreen.points)
        return row - Layout.rowsBeforeTheFirstDrawer
    }
}

private struct LiftedDrawer: View {
    let name: String

    var body: some View {
        Text(name)
            .drawerName()
            .lineLimit(1)
            .padding(.horizontal, Layout.side)
            .frame(height: Layout.height)
            .frame(maxWidth: Layout.widest)
            .fixedSize(horizontal: false, vertical: true)
            .background(Palette.surface, in: shape)
            .contentShape(.dragPreview, shape)
    }

    private var shape: some Shape {
        RoundedRectangle(cornerRadius: Layout.corner)
    }
}

extension UTType {
    fileprivate static let drawer = UTType(exportedAs: "com.rontho14.note.drawer")
}

extension NSItemProvider {
    fileprivate convenience init(lifting id: DrawerID) {
        self.init()
        suggestedName = id.rawValue.uuidString
        registerDataRepresentation(for: .drawer, visibility: .ownProcess) { load in
            load(Data(), nil)
            return nil
        }
    }

    fileprivate var liftedDrawer: DrawerID? {
        suggestedName.flatMap(UUID.init(uuidString:)).map(DrawerID.init(rawValue:))
    }
}

private enum Layout {
    static let rowsBeforeTheFirstDrawer = 1
    static let side: CGFloat = 14
    static let height: CGFloat = 62
    static let widest: CGFloat = 320
    static let corner: CGFloat = 8
}
