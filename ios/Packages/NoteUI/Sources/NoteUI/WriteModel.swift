import Foundation
import NoteCore
import NoteTelemetry
import Observation
import SwiftUI

@Observable
final class WriteModel {
    var text = "" {
        didSet {
            autosave.typed(at: .now)
            pages.sourceChanged()
            let content: WriteContent = Note.isEmpty(text) ? .blank : .written
            if content != self.content {
                self.content = content
            }
            refreshHoldsLeaving()
        }
    }
    var selection: TextSelection?
    private(set) var leaving = Leaving.free
    private(set) var content = WriteContent.blank
    private(set) var storing = Storing.working
    var saveSheet: Showing<SaveSheetFields> {
        if case .asking(let fields) = sheet { .shown(fields) } else { .hidden }
    }
    var page: ViewPage {
        content == .blank ? .blank : pages.page(showing: text)
    }

    private var autosave = Autosave()
    private var away = AppAway.here
    private var pages = PageCache()
    private var stored = StoredNote.notYet {
        didSet {
            if stored.title != oldValue.title {
                pages.sourceChanged()
            }
            refreshHoldsLeaving()
        }
    }
    private var sheet = SaveSheetState.hidden
    private var drawerForANewNote = NoteDrawer.unsorted
    private let changes: ChangeQueue

    init(changes: ChangeQueue) {
        self.changes = changes
    }

    func loadRecentUnsavedNote(now: Date) async throws {
        try await showIfFound(
            { storage in
                let recent = try await storage.mostRecentUnsavedNote(modifiedAfter: Reopening.cutoff(now: now))
                return self.content == .blank ? recent : nil
            },
            caretAt: \.cursorIndex, saying: { _ in }, orNone: ())
    }

    func fileNextNote(in drawer: NoteDrawer) async {
        await changes.run { _ in self.drawerForANewNote = drawer }
    }

    func storeWhenDue() async {
        guard case .at(let due) = autosave.due else {
            return
        }
        do {
            try await Task.sleep(until: due, clock: .continuous)
        } catch {
            return
        }
        await storeText(now: .now)
    }

    func storeText(now: Date) async {
        await changes.run { await self.writeText(now: now, to: $0) }
    }

    func open(id: NoteID) async throws -> Opened {
        try await showIfFound(
            { try await $0.note(id: id) },
            caretAt: { $0.isDraft ? $0.cursorIndex : $0.text.startIndex }, saying: Opened.init, orNone: .nothing)
    }

    func open(id: NoteID, caretAt offset: Int) async throws -> Opened {
        try await showIfFound(
            { try await $0.note(id: id) }, caretAt: { $0.index(atUTF8Offset: offset) }, saying: Opened.init,
            orNone: .nothing)
    }

    func storeOnLeavingTheApp(now: Date) async {
        await changes.run { storage in
            self.away = .leftAt(now)
            await self.writeText(now: now, to: storage)
        }
    }

    func returnToForeground(now: Date) async {
        await changes.run { storage in
            defer { self.away = .here }
            if case .failing = self.storing {
                await self.writeText(now: now, to: storage)
            }
            guard self.nothingWaitsToBeStored, self.sheet == .hidden, case .leftAt(let left) = self.away,
                !Reopening.keeps(leftAt: left, now: now)
            else {
                return
            }
            self.showBlank()
        }
    }

    var viewRowAtCaret: Int {
        if case .built(let page, _) = page { page.row(at: caret) } else { 0 }
    }

    func returnFromView(showing shownRows: Range<Int>) {
        guard case .built(let page, _) = page else {
            return
        }
        let place = page.caret(caret, afterShowing: shownRows)
        if place != caret {
            selection = TextSelection(insertionPoint: place)
        }
    }

    func buildPage() async {
        guard case .started(let edition) = pages.startBuildingIfNeeded() else {
            return
        }
        pages.finish(await Self.page(text: text, title: stored.title), for: edition)
    }

    @concurrent private static func page(text: String, title: String?) async -> Page {
        await TimedOperation.pageBuild.measure { Page(text: text, title: title) }
    }

    func askToSave(now: Date) async throws {
        try await changes.run { storage in
            await self.writeText(now: now, to: storage)
            guard self.storing == .working, case .stored(let stored, _) = self.stored,
                let drawer = try await storage.drawer(of: stored.id)
            else {
                return
            }
            self.sheet = .asking(SaveSheetFields(title: stored.titleInTheField, drawer: drawer))
        }
    }

    func answerSaveSheet(_ answer: SaveSheetAnswer) {
        if case .asking(let fields) = sheet {
            sheet = .answered(answer, asked: fields)
        }
    }

    func dismissSaveSheet() {
        sheet = .hidden
    }

    func leave(now: Date) async -> LeftOn {
        await changes.run { storage in
            guard
                case .apply(let change) = LeavingWrite(
                    self.screen, over: self.stored, answer: self.sheet.outcome, now: now)
            else {
                return .nothingToShow
            }
            await self.apply(change, to: storage)
            guard self.storing == .working else {
                self.askAgainIfAnswered()
                return .textNotStored
            }
            let left: LeftOn =
                if case .stored(let note, _) = self.stored, !note.isDraft { .savedNote(note.id) } else {
                    .nothingToShow
                }
            self.showBlank()
            self.sheet = .hidden
            return left
        }
    }

    private func showIfFound<Shown: Sendable>(
        _ fetch: @escaping (any NoteStorage) async throws -> Note?,
        caretAt caret: @escaping (Note) -> String.Index,
        saying shown: @escaping (Note) -> Shown,
        orNone none: Shown
    ) async throws -> Shown {
        try await changes.run { storage in
            guard let note = try await fetch(storage), self.nothingWaitsToBeStored else {
                return none
            }
            self.show(note, caretAt: caret(note))
            return shown(note)
        }
    }

    private func show(_ note: Note, caretAt caret: String.Index) {
        stored = .stored(note, opened: note)
        drawerForANewNote = .unsorted
        text = note.text
        autosave.startedStoring()
        selection = TextSelection(insertionPoint: caret)
    }

    private func showBlank() {
        stored = .notYet
        drawerForANewNote = .unsorted
        text = ""
        autosave.startedStoring()
        selection = nil
    }

    private var nothingWaitsToBeStored: Bool {
        storing == .working && (content == .blank || autosave.due == .nothing)
    }

    private func askAgainIfAnswered() {
        switch sheet {
        case .answered(.save(let fields), _), .answered(.delete, let fields): sheet = .asking(fields)
        case .hidden, .asking: break
        }
    }

    private func writeText(now: Date, to storage: any NoteStorage) async {
        await apply(
            TextChange(storing: screen, over: stored, now: now, newID: NoteID(rawValue: UUID())), to: storage)
    }

    private func apply(_ change: TextChange, to storage: any NoteStorage) async {
        autosave.startedStoring()
        do {
            try await carryOut(change, on: storage)
            storing = .working
        } catch {
            storing = .failing(NoteStorageError(error))
        }
    }

    private func carryOut(_ change: TextChange, on storage: any NoteStorage) async throws {
        switch change {
        case .nothing:
            return
        case .start(let note):
            try await storage.save(note, in: drawerForANewNote)
            stored = stored.storing(note)
        case .store(let note):
            try await storage.save(note)
            stored = stored.storing(note)
        case .save(let note):
            try await TimedOperation.noteSave.measure { try await storage.save(note) }
            stored = stored.storing(note)
        case .file(let note, let drawer):
            try await TimedOperation.noteSave.measure { try await storage.save(note, in: drawer) }
            stored = stored.storing(note)
        case .delete(let id):
            try await storage.deletePermanently(id: id)
            stored = .notYet
        case .trash(let note):
            try await storage.save(note)
            stored = .notYet
        }
    }

    private func refreshHoldsLeaving() {
        let leaving: Leaving = LeavingWrite.asksFirst(screen, over: stored) ? .held : .free
        if leaving != self.leaving {
            self.leaving = leaving
        }
    }

    private var screen: TextOnScreen {
        content == .blank ? .erased : .typed(text, caret: caret)
    }

    private var caret: String.Index {
        switch selection?.indices {
        case .selection(let range):
            range.upperBound
        case .multiSelection(let ranges):
            ranges.ranges.last?.upperBound ?? text.endIndex
        case nil:
            text.endIndex
        @unknown default:
            text.endIndex
        }
    }
}

private enum SaveSheetState: Equatable {
    case hidden
    case asking(SaveSheetFields)
    case answered(SaveSheetAnswer, asked: SaveSheetFields)

    var outcome: SaveSheetOutcome {
        if case .answered(let answer, _) = self { .answered(answer) } else { .unanswered }
    }
}

enum ViewPage {
    case blank
    case plain(text: String)
    case built(Page, PageEdition)
}

enum WriteContent: Equatable {
    case blank
    case written
}

enum Opened: Equatable {
    case savedNote
    case draft
    case nothing

    init(_ note: Note) {
        self = note.isDraft ? .draft : .savedNote
    }
}

private enum AppAway {
    case here
    case leftAt(Date)
}

enum LeftOn: Equatable {
    case savedNote(NoteID)
    case nothingToShow
    case textNotStored
}

enum Storing: Equatable {
    case working
    case failing(NoteStorageError)
}

enum Leaving: Equatable {
    case free
    case held
}
