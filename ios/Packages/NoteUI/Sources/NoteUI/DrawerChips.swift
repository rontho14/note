import NoteCore
import SwiftUI

struct DrawerChips: View {
    @Bindable var model: DrawersModel
    @Binding var chosen: NoteDrawer
    @State private var height: CGFloat = 0
    @FocusState private var focused: DrawerID?
    @Environment(StoreTrouble.self) private var trouble

    var body: some View {
        ScrollView(.vertical) {
            ChipFlow(spacing: Layout.gap) {
                chip("Unsorted", font: Typeface.unsortedChip, drawer: .unsorted)
                if case .read(let list) = model.drawers {
                    ForEach(list.drawers) { drawer in
                        if model.naming == .typing(drawer.id) {
                            nameField(drawer.id)
                        } else {
                            chip(drawer.name, font: Typeface.chip, drawer: .drawer(drawer.id))
                        }
                    }
                    if model.naming == .nothing {
                        addButton
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGFloat.self, of: \.size.height) { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(maxHeight: height)
        .onChange(of: focused) { left, _ in
            if let left {
                finishNaming(left)
            }
        }
    }

    private func chip(_ name: String, font: Font, drawer: NoteDrawer) -> some View {
        Button {
            chosen = drawer
            trouble.startTap(.changing) { try await model.finishNaming() }
        } label: {
            Text(name)
                .font(font)
                .lineLimit(1)
                .foregroundStyle(chosen == drawer ? Palette.surface : Palette.ink)
                .chipShape()
                .background(Capsule().fill(chosen == drawer ? Palette.accent : Color.clear))
                .overlay { Capsule().strokeBorder(chosen == drawer ? Palette.accent : Palette.second, lineWidth: 1) }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(chosen == drawer ? .isSelected : [])
        .accessibilityIdentifier(AccessibilityID.saveDrawer(drawer))
    }

    private func nameField(_ id: DrawerID) -> some View {
        Text(model.typedName)
            .lineLimit(1)
            .hidden()
            .frame(minWidth: Layout.emptyName, alignment: .leading)
            .padding(.trailing, Layout.caret)
            .overlay {
                TextField("", text: $model.typedName)
                    .foregroundStyle(Palette.ink)
                    .tint(Palette.accent)
                    .submitLabel(.done)
                    .focused($focused, equals: id)
                    .onSubmit { finishNaming(id) }
                    .onAppear { focused = id }
                    .accessibilityLabel("Drawer name")
                    .accessibilityIdentifier(AccessibilityID.saveName)
            }
            .font(Typeface.chip)
            .chipShape()
            .overlay { Capsule().strokeBorder(Palette.accent, lineWidth: Layout.namingBorder) }
    }

    private var addButton: some View {
        Button {
            trouble.startTap(.changing) { try await model.startAdding() }
        } label: {
            PlusIcon()
                .stroke(Palette.accentText, style: .icon)
                .frame(width: Layout.icon, height: Layout.icon)
                .frame(width: Layout.height, height: Layout.height)
                .overlay {
                    Circle().strokeBorder(Palette.second, style: StrokeStyle(lineWidth: 1, dash: Layout.dash))
                }
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("New drawer")
        .accessibilityIdentifier(AccessibilityID.saveAdd)
    }

    private func finishNaming(_ id: DrawerID) {
        trouble.startTap(.changing) {
            if case .drawer(let named) = try await model.finishNaming(id) {
                chosen = .drawer(named)
            }
        }
    }
}

extension View {
    fileprivate func chipShape() -> some View {
        padding(.horizontal, Layout.side)
            .frame(height: Layout.height)
            .contentShape(Capsule())
    }
}

private enum Layout {
    static let gap: CGFloat = 6
    static let height: CGFloat = 44
    static let side: CGFloat = 13
    static let icon: CGFloat = 24
    static let dash: [CGFloat] = [3, 3]
    static let emptyName: CGFloat = 24
    static let caret: CGFloat = 4
    static let namingBorder: CGFloat = 1.5
}
