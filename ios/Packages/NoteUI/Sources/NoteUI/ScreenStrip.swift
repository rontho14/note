public import NoteCore
public import SwiftUI

/// The screens side by side, drawers, notes, write and view, moved one at a time by a swipe. The app opens on write.
public struct ScreenStrip: View {
    /// The screens in the strip's order, each numbered by its page.
    enum Position: Int, CaseIterable {
        case drawers, notes, write, view

        /// The anchor that rests the strip on write before its first layout: write's page over the last page, since
        /// the anchor lines up the same point of the strip and the screen.
        static let writeAnchor = UnitPoint(x: CGFloat(write.rawValue) / CGFloat(allCases.count - 1), y: 0)

        /// The screen beside this one toward `side`, or this one at the strip's end.
        func neighbor(toward side: HorizontalEdge) -> Position {
            Position(rawValue: rawValue + (side == .leading ? -1 : 1)) ?? self
        }

        /// Whether this screen shows `screen`'s note, as view shows write's.
        func showsTheNote(of screen: Position) -> Bool {
            self == .view && screen == .write
        }
    }

    private let onKeyboardUp: () -> Void
    @State private var writeModel: WriteModel
    @State private var notesModel: NotesModel
    @State private var drawersModel: DrawersModel
    @State private var searchModel: SearchModel
    // check-named-states: allowed until 2027-05-25 by rontho14: scrollPosition(id:) binds an optional id.
    @State private var position: Position? = .write
    /// The screen the strip rests on. `position` follows the scroll as it moves, so a drag from write that springs
    /// back passes through notes; this changes only once the strip stops.
    @State private var restingPosition: Position = .write

    /// `onKeyboardUp` runs each time the write screen's keyboard finishes appearing.
    public init(storage: any NoteStorage, onKeyboardUp: @escaping () -> Void) {
        let changes = NoteChanges(storage: storage)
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
        .background(Palette.paper)
        .overlay { saveSheet }
        .overlay { renameSheet }
    }

    /// The screen at `position`.
    @ViewBuilder private func screen(_ position: Position) -> some View {
        switch position {
        case .drawers:
            DrawersScreen(model: drawersModel)
        case .notes:
            NotesScreen(
                model: notesModel, search: searchModel, place: place(of: .notes), onOpen: open,
                onOpenResult: openResult)
        case .write:
            WriteScreen(
                model: writeModel, place: place(of: .write), onKeyboardUp: onKeyboardUp,
                onLeftOnSaved: notesModel.showSaved)
        case .view:
            ViewScreen(model: writeModel, place: place(of: .view))
        }
    }

    /// The save sheet over the draft on write: its title field, then delete and save.
    @ViewBuilder private var saveSheet: some View {
        if case .up(let title) = writeModel.saveSheet {
            TitleSheet(
                title: title, purpose: .save(onDelete: { answerAndLeave(.delete) }),
                onSave: { title in answerAndLeave(.save(title: title)) },
                onDismiss: writeModel.dismissSaveSheet)
        }
    }

    /// The rename sheet for the note held on notes.
    @ViewBuilder private var renameSheet: some View {
        if case .up(let stored) = notesModel.renameSheet {
            TitleSheet(
                title: stored, purpose: .rename,
                onSave: { title in startNotesChange { try await notesModel.finishRenaming(typed: title) } },
                onDismiss: notesModel.stopRenaming)
        }
    }

    /// Lowers the sheet with `answer` and leaves write for notes in the same step, so the editor never takes focus on
    /// the way out. Leaving write carries the answer out.
    private func answerAndLeave(_ answer: SaveSheetAnswer) {
        writeModel.answerSaveSheet(answer)
        move(to: .notes)
    }

    /// Leaves write for notes, or raises the save sheet first while write holds text never saved. Both a held drag and
    /// VoiceOver's scroll come here.
    private func swipeTowardNotes() {
        switch writeModel.leaving {
        case .held:
            startNotesChange { try await writeModel.askToSave(now: .now) }
        case .free:
            move(to: .notes)
        }
    }

    /// VoiceOver's scroll on `screen`, which the strip's paging never sees: a sideways one moves one screen toward
    /// `edge`, and one up or down is left to the screen. Toward notes from write it asks to save first, as a held drag
    /// does.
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

    /// Moves to `screen` without a drag: a sheet's answer, a tapped note, or VoiceOver's scroll, which the strip's
    /// paging never sees. The strip counts as resting there at once, so a screen it leaves, such as write, lets go of
    /// the keyboard on the way out.
    private func move(to screen: Position) {
        restingPosition = screen
        withAnimation { position = screen }
    }

    /// Builds view's page as the strip starts moving off write, by a drag or VoiceOver's scroll, so it is ready if the
    /// strip lands on view. A drag's direction isn't known when it starts, so a drag toward notes builds it too.
    private func prepareView(movingOff screen: Position) {
        if screen == .write {
            Task { await writeModel.buildPage() }
        }
    }

    /// Where the strip rests, as `screen` sees it.
    private func place(of screen: Position) -> StripPlace {
        if restingPosition == screen {
            .resting
        } else if restingPosition.showsTheNote(of: screen) {
            .shownBesideResting
        } else {
            .away
        }
    }

    /// Shows the note a search found on write with the caret at its match, a saved note too, since only write has a
    /// caret. Leaving notes empties the search bar.
    private func openResult(_ result: SearchResult) {
        startNotesChange {
            switch try await writeModel.open(id: result.id, caretAt: result.line.caret) {
            case .savedNote, .draft:
                move(to: .write)
            case .nothing:
                break
            }
        }
    }

    /// Shows the note `id`: a saved note on view, to be read, and a draft on write, to go on writing.
    private func open(_ id: NoteID) {
        startNotesChange {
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
