import NoteCore
import SwiftUI

struct DrawersScreen: View {
    private nonisolated static let space = "drawers screen"

    @Bindable var model: DrawersModel
    let notes: NotesModel
    let place: StripPlace
    let onOpen: (NoteID) -> Void
    @State private var isShowingTrash = false
    @State private var screenHeight: CGFloat = 0
    @State private var listTop: CGFloat = 0
    @State private var trashPlace = TrashPlace.notShown
    @State private var trashLid = TrashLid.closed
    @State private var asksToDelete: DrawerSummary?
    @FocusState private var focused: DrawerID?
    @Environment(StoreTrouble.self) private var trouble
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TimelineView(.everyMinute) { context in
            ScrollView(.vertical) {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if case .read(let list) = model.drawers {
                        rows(of: list, now: context.date)
                    }
                }
                .animation(.easeOut, value: model.openDrawers)
                .animation(.easeOut, value: model.drag)
                .padding(.horizontal, ListLayout.side)
                .padding(.top, ListLayout.contentTop)
                .padding(.bottom, Layout.listBottom)
                .frame(minHeight: screenHeight, alignment: .top)
                .contentShape(Rectangle())
                .onGeometryChange(for: CGFloat.self) {
                    $0.frame(in: .named(Self.space)).minY
                } action: {
                    listTop = $0
                }
            }
            .scrollDismissesKeyboard(.immediately)
            .onGeometryChange(for: CGFloat.self, of: \.size.height) { screenHeight = $0 }
        }
        .ignoresSafeArea(.container, edges: .top)
        .overlay(alignment: .bottomTrailing) {
            if model.naming == .nothing {
                trash
            }
        }
        .coordinateSpace(.named(Self.space))
        .takesWhatIsLifted(onDrag: drag, onExit: dragOut, onDrop: drop)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.drawers)
        .task { await trouble.runUpkeep(.drawers) { try await model.followDrawers() } }
        .task(id: model.notesToRead) {
            await trouble.runUpkeep(.openDrawers) { try await model.followOpenDrawers() }
        }
        .task { await trouble.runUpkeep(.trash) { try await model.followTrash() } }
        .onChange(of: scenePhase, initial: true) { _, phase in
            switch phase {
            case .active: trouble.startUpkeep(.purge) { try await model.purgeExpired(now: .now) }
            case .background:
                dragOut()
                trouble.startTap(.changing) { try await model.finishNaming() }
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

    @ViewBuilder private func rows(of list: DrawerList, now: Date) -> some View {
        row(.unsorted, name: "Unsorted", count: list.unsortedCount, place: .unsorted)
            .accessibilityIdentifier(AccessibilityID.drawersUnsorted)
        contents(of: .unsorted, now: now)
        ForEach(Array(list.drawers.enumerated()), id: \.element.id) { index, drawer in
            if model.naming == .typing(drawer.id) {
                nameField(drawer.id, number: index + 1)
            } else {
                namedRow(drawer, number: index + 1, isLast: index == list.drawers.count - 1)
            }
            contents(of: .drawer(drawer.id), now: now)
        }
        if model.naming == .nothing {
            addButton
        }
    }

    private func namedRow(_ drawer: DrawerSummary, number: Int, isLast: Bool) -> some View {
        row(.drawer(drawer.id), name: drawer.name, count: drawer.noteCount, place: .numbered(number))
            .liftsDrawer(drawer)
            .contextMenu {
                Button("Rename", systemImage: "pencil") {
                    trouble.startTap(.changing) { try await model.startRenaming(drawer) }
                }
                .accessibilityIdentifier(AccessibilityID.drawersRename)
                Button("Delete", systemImage: "trash") { asksToDelete = drawer }
                    .accessibilityIdentifier(AccessibilityID.drawersDelete)
            }
            .accessibilityActions {
                if number > 1 {
                    Button("Move up") { move(drawer.id, to: number - 2) }
                }
                if !isLast {
                    Button("Move down") { move(drawer.id, to: number) }
                }
            }
            .accessibilityIdentifier(AccessibilityID.drawersRow(drawer.id))
    }

    private func drag(_ lifted: Lifted, to finger: CGPoint) -> DropOperation {
        focused = nil
        switch lifted {
        case .drawer(let id):
            let row = Int((finger.y - listTop - ListLayout.contentTop) / DrawerRowHeight.onTheScreen.points)
            model.drag(id, over: row - Layout.rowsBeforeTheFirstDrawer)
            return .move
        case .note:
            let isNearTheTrash = trashPlace.isNear(finger)
            trashLid = isNearTheTrash ? .open : .closed
            return isNearTheTrash ? .move : .cancel
        }
    }

    private func dragOut() {
        model.dragOut()
        trashLid = .closed
    }

    private func drop(_ lifted: Lifted) {
        trashLid = .closed
        trouble.startTap(.changing) {
            switch lifted {
            case .drawer: try await model.drop()
            case .note(let id): try await model.moveToTrash(id, now: .now)
            }
        }
    }

    private func move(_ id: DrawerID, to place: Int) {
        trouble.startTap(.changing) { try await model.move(id, to: place) }
    }

    private func row(_ drawer: NoteDrawer, name: String, count: Int, place: DrawerPlace) -> some View {
        let isOpen = model.openDrawers.contains(drawer)
        let isDragged = model.isDragged(drawer)
        return Button {
            model.openOrClose(drawer)
        } label: {
            DrawerRow(place: place, underline: isOpen ? .aboveItsNotes : .hairline) {
                Group {
                    switch drawer {
                    case .unsorted:
                        Text(name)
                            .font(Typeface.unsorted)
                            .foregroundStyle(Palette.second)
                    case .drawer:
                        Text(name)
                            .drawerName()
                    }
                }
                .lineLimit(1)
                .truncationMode(.tail)
                .opacity(isDragged ? 0 : 1)
                Spacer(minLength: Layout.countGap)
                DrawerCount(count: count)
                    .opacity(isDragged ? 0 : 1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityValue(isOpen ? "\(count.formatted()), open" : count.formatted())
    }

    @ViewBuilder private func contents(of drawer: NoteDrawer, now: Date) -> some View {
        if case .shown(let summaries) = model.contents(of: drawer) {
            if summaries.isEmpty {
                EmptyDrawerRow()
                    .accessibilityIdentifier(AccessibilityID.drawersEmpty)
            }
            ForEach(Array(summaries.enumerated()), id: \.element.id) { index, summary in
                noteRow(summary, now: now)
                    .onAppear { model.readFurtherIfNeeded(in: drawer, shownTo: index) }
            }
            DrawerEnd()
        }
    }

    private func noteRow(_ summary: NoteSummary, now: Date) -> some View {
        Button {
            onOpen(summary.id)
        } label: {
            DrawerNoteRow(note: summary, now: now)
        }
        .buttonStyle(.plain)
        .liftsNote(summary)
        .noteMenu(for: summary.id, notes: notes) {
            try await model.moveToTrash(summary.id, now: .now)
        }
        .accessibilityIdentifier(AccessibilityID.drawersNote(summary.id))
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
                    TrashButton(count: trash.count, lid: trashLid) { isShowingTrash = true }
                        .onGeometryChange(for: CGRect.self) {
                            $0.frame(in: .named(Self.space))
                        } action: {
                            trashPlace = .shown($0)
                        }
                        .onDisappear { trashPlace = .notShown }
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
    func drawerName() -> some View {
        font(Typeface.drawer)
            .tracking(Layout.nameTracking)
            .foregroundStyle(Palette.ink)
    }
}

private enum Layout {
    static let rowsBeforeTheFirstDrawer = 1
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
