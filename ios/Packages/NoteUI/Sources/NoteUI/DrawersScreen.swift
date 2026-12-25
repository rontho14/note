import NoteCore
import SwiftUI

struct DrawersScreen: View {
    @Bindable var model: DrawersModel
    let place: StripPlace
    @State private var isShowingTrash = false
    @State private var asksToDelete: DrawerSummary?
    @FocusState private var focused: DrawerID?
    @Environment(StoreTrouble.self) private var trouble
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ScrollView(.vertical) {
            LazyVStack(alignment: .leading, spacing: 0) {
                unsorted
                if case .read(let list) = model.drawers {
                    rows(of: list.drawers)
                }
            }
            .padding(.horizontal, ListLayout.side)
            .padding(.top, ListLayout.contentTop)
            .padding(.bottom, Layout.listBottom)
        }
        .scrollDismissesKeyboard(.immediately)
        .ignoresSafeArea(.container, edges: .top)
        .overlay(alignment: .bottomTrailing) {
            if model.naming == .nothing {
                trash
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.drawers)
        .task { await trouble.runUpkeep(.drawers) { try await model.followDrawers() } }
        .task { await trouble.runUpkeep(.trash) { try await model.followTrash() } }
        .onChange(of: scenePhase, initial: true) { _, phase in
            switch phase {
            case .active: trouble.startUpkeep(.purge) { try await model.purgeExpired(now: .now) }
            case .background: trouble.startTap(.changing) { try await model.finishNaming() }
            default: break
            }
        }
        .onChange(of: focused) { left, _ in
            if let left {
                finishNaming(left)
            }
        }
        .onChange(of: place) { _, place in
            if place == .away {
                focused = nil
            } else if case .typing(let id) = model.naming {
                focused = id
            }
        }
        .sheet(isPresented: $isShowingTrash, onDismiss: model.showRestoredBubble) {
            TrashSheet(model: model)
        }
        .sheet(item: $asksToDelete) { drawer in
            DeleteDrawerSheet(drawer: drawer) {
                trouble.startTap(.changing) { try await model.delete(drawer.id) }
            }
        }
    }

    private var unsorted: some View {
        DrawerRow(place: .unsorted, underline: .hairline) {
            Text("Unsorted")
                .font(Typeface.unsorted)
                .foregroundStyle(Palette.second)
                .accessibilityIdentifier(AccessibilityID.drawersUnsorted)
            Spacer(minLength: Layout.countGap)
            if case .read(let list) = model.drawers {
                DrawerCount(count: list.unsortedCount)
                    .accessibilityIdentifier(AccessibilityID.drawersCount)
            }
        }
    }

    @ViewBuilder private func rows(of drawers: [DrawerSummary]) -> some View {
        ForEach(Array(drawers.enumerated()), id: \.element.id) { index, drawer in
            if model.naming == .typing(drawer.id) {
                nameField(drawer.id, number: index + 1)
            } else {
                row(drawer, number: index + 1)
            }
        }
        if model.naming == .nothing {
            addButton
        }
    }

    private func row(_ drawer: DrawerSummary, number: Int) -> some View {
        DrawerRow(place: .numbered(number), underline: .hairline) {
            Text(drawer.name)
                .drawerName()
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: Layout.countGap)
            DrawerCount(count: drawer.savedNoteCount)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(drawer.name)
        .accessibilityValue(Text(drawer.savedNoteCount, format: .number))
        .contextMenu {
            Button("Rename", systemImage: "pencil") {
                trouble.startTap(.changing) { try await model.startRenaming(drawer) }
            }
            .accessibilityIdentifier(AccessibilityID.drawersRename)
            Button("Delete", systemImage: "trash") { asksToDelete = drawer }
                .accessibilityIdentifier(AccessibilityID.drawersDelete)
        }
        .accessibilityIdentifier(AccessibilityID.drawersRow(drawer.id))
    }

    private func nameField(_ id: DrawerID, number: Int) -> some View {
        DrawerRow(place: .numbered(number), underline: .naming) {
            TextField("", text: $model.typedName)
                .drawerName()
                .tint(Palette.accent)
                .submitLabel(.done)
                .focused($focused, equals: id)
                .onSubmit { finishNaming(id) }
                .onAppear {
                    if place == .resting {
                        focused = id
                    }
                }
                .accessibilityLabel("Drawer name")
                .accessibilityIdentifier(AccessibilityID.drawersName)
        }
    }

    private var addButton: some View {
        Button {
            trouble.startTap(.changing) { try await model.startAdding() }
        } label: {
            PlusIcon()
                .stroke(Palette.accentText, style: .icon)
                .frame(width: Layout.icon, height: Layout.icon)
                .frame(width: Layout.addSize, height: Layout.addSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.top, Layout.addTop)
        .padding(.leading, Layout.addLeading)
        .accessibilityLabel("New drawer")
        .accessibilityIdentifier(AccessibilityID.drawersAdd)
    }

    private func finishNaming(_ id: DrawerID) {
        trouble.startTap(.changing) { try await model.finishNaming(id) }
    }

    private var trash: some View {
        VStack(alignment: .trailing, spacing: Layout.bubbleGap) {
            if case .shown(let restored) = model.restoredBubble {
                RestoredBubble(kind: restored)
            }
            TimelineView(.everyMinuteFromNow) { context in
                if case .read(let trash) = model.trash(listedAt: context.date) {
                    TrashButton(count: trash.count) { isShowingTrash = true }
                }
            }
            .fixedSize()
        }
        .animation(.easeOut, value: model.restoredBubble)
        .padding(.trailing, Layout.trashSide)
        .padding(.bottom, Layout.trashBottom)
    }
}

extension View {
    fileprivate func drawerName() -> some View {
        font(Typeface.drawer)
            .tracking(Layout.nameTracking)
            .foregroundStyle(Palette.ink)
    }
}

private enum Layout {
    static let nameTracking: CGFloat = -0.28
    static let countGap: CGFloat = 12
    static let addTop: CGFloat = 10
    static let addLeading: CGFloat = 24
    static let addSize: CGFloat = 48
    static let icon: CGFloat = 24
    static let trashSide: CGFloat = 20
    static let trashBottom: CGFloat = 16
    static let listBottom: CGFloat = 84
    static let bubbleGap: CGFloat = 6
}
