import Foundation
import NoteCore
import SwiftUI
import UniformTypeIdentifiers

extension View {
    func liftsDrawer(named name: String, id: DrawerID, onLift: @escaping () -> Void) -> some View {
        onDrag {
            onLift()
            let provider = NSItemProvider.liftedDrawer
            provider.suggestedName = id.rawValue.uuidString
            return provider
        } preview: {
            LiftedDrawer(name: name)
        }
    }

    func takesDraggedDrawers(
        onName: @escaping (String) -> Void, onDrag: @escaping (Int) -> Void, onExit: @escaping () -> Void, onDrop: @escaping () -> Void
    ) -> some View {
        self.onDrop(of: [.drawer], delegate: DrawerDrop(onName: onName, onDrag: onDrag, onExit: onExit, onDrop: onDrop))
    }
}

private struct DrawerDrop: DropDelegate {
    let onName: (String) -> Void
    let onDrag: (Int) -> Void
    let onExit: () -> Void
    let onDrop: () -> Void

    func dropEntered(info: DropInfo) {
        onName("enter[\(info.itemProviders(for: [.drawer]).first?.suggestedName ?? "none")]")
        onDrag(place(under: info.location))
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        onDrag(place(under: info.location))
        return DropProposal(operation: .move)
    }

    func dropExited(info: DropInfo) {
        onExit()
    }

    func performDrop(info: DropInfo) -> Bool {
        onName("perform[\(info.itemProviders(for: [.drawer]).first?.suggestedName ?? "none")]")
        onDrop()
        return true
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
    fileprivate static var liftedDrawer: NSItemProvider {
        let provider = NSItemProvider()
        provider.registerDataRepresentation(for: .drawer, visibility: .ownProcess) { load in
            load(Data(), nil)
            return nil
        }
        return provider
    }
}

private enum Layout {
    static let rowsBeforeTheFirstDrawer = 1
    static let side: CGFloat = 14
    static let height: CGFloat = 62
    static let widest: CGFloat = 320
    static let corner: CGFloat = 8
}
