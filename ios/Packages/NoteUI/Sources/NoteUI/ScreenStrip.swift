public import NoteCore
public import SwiftUI

public struct ScreenStrip: View {
    enum Position: Int, CaseIterable {
        case drawers, notes, write, view

        static let writeAnchor = UnitPoint(x: CGFloat(write.rawValue) / CGFloat(allCases.count - 1), y: 0)

        func neighbor(toward side: HorizontalEdge) -> Position {
            Position(rawValue: rawValue + (side == .leading ? -1 : 1)) ?? self
        }

        func showsTheNote(of screen: Position) -> Bool {
            self == .view && screen == .write
        }
    }

    private let onKeyboardUp: () -> Void
    @State private var writeModel: WriteModel
    @State private var notesModel: NotesModel
    @State private var drawersModel: DrawersModel
    @State private var searchModel: SearchModel
    @State private var trouble = StoreTrouble()
    @State private var position: Position? = .write
    @State private var restingPosition: Position = .write
    @State private var insetWithoutTheKeyboard: CGFloat = 0

    public init(storage: any NoteStorage, onKeyboardUp: @escaping () -> Void) {
        let changes = ChangeQueue(storage: storage)
        _writeModel = State(initialValue: WriteModel(changes: changes))
        _notesModel = State(initialValue: NotesModel(changes: changes))
        _drawersModel = State(initialValue: DrawersModel(changes: changes))
        _searchModel = State(initialValue: SearchModel(changes: changes))
        self.onKeyboardUp = onKeyboardUp
    }

    public var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 0) {
                ForEach(Position.allCases, id: \.self) { position in
                    screen(position)
                        .containerRelativeFrame(.horizontal)
                        .accessibilityScrollAction { edge in scroll(from: position, toward: edge) }
                }
            }
            .scrollTargetLayout()
            .overlay(alignment: .bottomLeading) {
                Footer(current: $position, bottomInset: insetWithoutTheKeyboard, onTap: goFromTheFooter)
                    .containerRelativeFrame(.horizontal)
                    .staysInPlace(throughPage: Position.notes.rawValue)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .ignoresSafeArea(.container, edges: .bottom)
            }
        }
        .scrollTargetBehavior(
            StripPaging(
                heldPage: Position.write.rawValue, leavingTheHeldPage: writeModel.leaving,
                onHeldSwipe: swipeTowardNotes)
        )
        .scrollIndicators(.hidden)
        .scrollPosition(id: $position)
        .onScrollPhaseChange { _, phase in
            if phase == .interacting {
                prepareView(movingOff: restingPosition)
            }
            if phase == .idle, let position {
                restingPosition = position
            }
        }
        .defaultScrollAnchor(Position.writeAnchor)
        .onChange(of: writeModel.content) { _, content in
            if content == .blank, restingPosition == .view {
                move(to: .write)
            }
        }
        .background {
            Color.clear
                .onGeometryChange(for: CGFloat.self, of: \.safeAreaInsets.bottom) { insetWithoutTheKeyboard = $0 }
                .ignoresSafeArea(.keyboard, edges: .bottom)
        }
        .background(Palette.paper)
        .overlay { saveSheet }
        .overlay { renameSheet }
        .sheet(item: noteToMove) { note in
            MoveSheet(drawers: drawersModel.drawers, current: note.drawer) { drawer in
                trouble.startTap(.changing) { try await notesModel.finishMoving(to: drawer) }
            }
        }
        .storeNotice(notice, onRespond: respond)
        .environment(trouble)
    }

    private var notice: Showing<StoreNotice> {
        switch writeModel.storing {
        case .failing(let error): .shown(StoreNotice(failed: .saving, error: error))
        case .working: trouble.notice
        }
    }

    private func respond(to notice: StoreNotice) {
        if notice.failed == .saving {
            Task { await writeModel.storeText(now: .now) }
        } else {
            trouble.respond(to: notice)
        }
    }

    @ViewBuilder private func screen(_ position: Position) -> some View {
        switch position {
        case .drawers:
            DrawersScreen(model: drawersModel, notes: notesModel, place: place(of: .drawers), onOpen: open)
                .safeAreaPadding(.bottom, Footer.height)
        case .notes:
            NotesScreen(
                model: notesModel, search: searchModel, place: place(of: .notes), onOpen: open,
                onOpenResult: openResult
            )
            .safeAreaPadding(.bottom, Footer.height)
        case .write:
            WriteScreen(
                model: writeModel, place: place(of: .write), onKeyboardUp: onKeyboardUp,
                onLeft: finishLeavingWrite)
        case .view:
            ViewScreen(model: writeModel, place: place(of: .view))
        }
    }

    @ViewBuilder private var saveSheet: some View {
        if case .shown(let fields) = writeModel.saveSheet {
            SaveSheet(
                fields: fields, drawers: drawersModel, onSave: { fields in answerAndLeave(.save(fields)) },
                onDelete: { answerAndLeave(.delete) }, onDismiss: writeModel.dismissSaveSheet)
        }
    }

    @ViewBuilder private var renameSheet: some View {
        if case .shown(let stored) = notesModel.renameSheet {
            TitleSheet(
                title: stored, identifiers: AccessibilityID.rename,
                onSave: { title in trouble.startTap(.changing) { try await notesModel.finishRenaming(typed: title) } },
                onDismiss: notesModel.stopRenaming)
        }
    }

    private var noteToMove: Binding<NoteToMove?> {
        Binding {
            if case .shown(let note) = notesModel.moveSheet { note } else { nil }
        } set: { note in
            if note == nil {
                notesModel.stopMoving()
            }
        }
    }

    private func answerAndLeave(_ answer: SaveSheetAnswer) {
        guard case .shown = writeModel.saveSheet else {
            return
        }
        writeModel.answerSaveSheet(answer)
        move(to: .notes)
    }

    private func finishLeavingWrite(_ left: LeftOn) {
        switch left {
        case .savedNote(let id): notesModel.showSaved(id)
        case .nothingToShow: break
        case .textNotStored: move(to: .write)
        }
    }

    private func swipeTowardNotes() {
        switch writeModel.leaving {
        case .held:
            trouble.startTap(.changing) { try await writeModel.askToSave(now: .now) }
        case .free:
            move(to: .notes)
        }
    }

    private func scroll(from screen: Position, toward edge: Edge) {
        let side: HorizontalEdge
        switch edge {
        case .leading: side = .leading
        case .trailing: side = .trailing
        case .top, .bottom: return
        }
        if screen == .write, side == .leading {
            swipeTowardNotes()
        } else {
            prepareView(movingOff: screen)
            move(to: screen.neighbor(toward: side))
        }
    }

    private func goFromTheFooter(to screen: Position) {
        if screen == .write, restingPosition == .drawers {
            let drawer = drawersModel.drawerForANewNote
            Task { await writeModel.fileNextNote(in: drawer) }
        }
        move(to: screen)
    }

    private func move(to screen: Position) {
        restingPosition = screen
        withAnimation { position = screen }
    }

    private func prepareView(movingOff screen: Position) {
        if screen == .write {
            Task { await writeModel.buildPage() }
        }
    }

    private func place(of screen: Position) -> StripPlace {
        if restingPosition == screen {
            .resting
        } else if restingPosition.showsTheNote(of: screen) {
            .shownBesideResting
        } else {
            .away
        }
    }

    private func openResult(_ result: SearchResult) {
        trouble.startTap(.opening) {
            switch try await writeModel.open(id: result.id, caretAt: result.line.caret) {
            case .savedNote, .draft:
                move(to: .write)
            case .nothing:
                break
            }
        }
    }

    private func open(_ id: NoteID) {
        trouble.startTap(.opening) {
            switch try await writeModel.open(id: id) {
            case .savedNote:
                await writeModel.buildPage()
                move(to: .view)
            case .draft:
                move(to: .write)
            case .nothing:
                break
            }
        }
    }
}

extension View {
    fileprivate func staysInPlace(throughPage page: Int) -> some View {
        visualEffect { content, geometry in
            let scrolled = -geometry.frame(in: .scrollView).minX
            return content.offset(x: min(scrolled, CGFloat(page) * geometry.size.width))
        }
    }
}
