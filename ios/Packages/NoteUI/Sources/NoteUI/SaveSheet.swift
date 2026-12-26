import NoteCore
import SwiftUI

struct SaveSheet: View {
    let drawers: DrawersModel
    let onSave: (SaveSheetFields) -> Void
    let onDelete: () -> Void
    let onDismiss: () -> Void
    private let title: String
    @State private var chosen: NoteDrawer
    @Environment(StoreTrouble.self) private var trouble

    init(
        fields: SaveSheetFields, drawers: DrawersModel, onSave: @escaping (SaveSheetFields) -> Void,
        onDelete: @escaping () -> Void, onDismiss: @escaping () -> Void
    ) {
        title = fields.title
        _chosen = State(initialValue: fields.drawer)
        self.drawers = drawers
        self.onSave = onSave
        self.onDelete = onDelete
        self.onDismiss = onDismiss
    }

    var body: some View {
        TitleSheet(title: title, identifiers: AccessibilityID.save, onSave: save, onDismiss: onDismiss) {
            DrawerChips(model: drawers, chosen: $chosen)
                .padding(.vertical, Layout.aroundChips)
        } besideSave: {
            DeleteButton(action: onDelete)
        }
        .onDisappear { trouble.startTap(.changing) { try await drawers.finishNaming() } }
    }

    private func save(titled title: String) {
        trouble.startTap(.changing) {
            let drawer: NoteDrawer =
                switch try await drawers.finishNaming() {
                case .drawer(let named): .drawer(named)
                case .nothing: chosen
                }
            onSave(SaveSheetFields(title: title, drawer: drawer))
        }
    }
}

private struct DeleteButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            TrashIcon()
                .stroke(Palette.second, style: .icon)
                .frame(width: Layout.icon, height: Layout.icon)
                .frame(width: PillLabel.height, height: PillLabel.height)
                .overlay { Circle().stroke(Palette.second, lineWidth: 1) }
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Delete")
        .accessibilityIdentifier(AccessibilityID.saveDelete)
    }
}

private enum Layout {
    static let aroundChips: CGFloat = 22
    static let icon: CGFloat = 24
}
