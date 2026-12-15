import Foundation
import NoteCore
import NoteTelemetry
import Observation
import SwiftUI

@Observable
final class WriteModel {
    var text = "" {
        didSet {
            pages.sourceChanged()
            let content: WriteContent = Note.isEmpty(text) ? .blank : .written
            if content == .written {
                lastText = text
            }
            if content != self.content {
                self.content = content
            }
            refreshHoldsLeaving()
        }
    }
    // check-named-states: allowed until 2027-05-25 by rontho14: TextEditor's selection binding is optional.
    var selection: TextSelection?
    private(set) var leaving = Leaving.free
    private(set) var content = WriteContent.blank
    var saveSheet: TitleSheetState {
        if case .asking(let title) = sheet { .up(title: title) } else { .down }
    }
    var page: ViewPage {
        content == .blank ? .blank : pages.page(showing: text)
    }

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
    private var lastText = ""
    private var sheet = SaveSheetState.hidden
    private let changes: ChangeQueue

    init(changes: ChangeQueue) {
        self.changes = changes
    }

    func loadRecentUnsavedNote(now: Date) async throws {
        try await showIfFound(
            { try await $0.mostRecentUnsavedNote(modifiedAfter: Reopening.cutoff(now: now)) },
            caretAt: \.cursorIndex, saying: { _ in }, orNone: ())
    }

    func storeText(now: Date) async throws {
        try await changes.run { try await self.writeText(now: now, to: $0) }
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

    func storeOnLeavingTheApp(now: Date) async throws {
        try await changes.run { storage in
            self.away = .leftAt(now)
            try await self.writeText(now: now, to: storage)
        }
    }

    func returnToForeground(now: Date) async throws {
        try await changes.run { _ in
            defer { self.away = .here }
            guard self.sheet == .hidden, case .stored = self.stored, case .leftAt(let left) = self.away,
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
        try await changes.run {
            try await self.writeText(now: now, to: $0)
            if case .stored(let stored) = self.stored {
                self.sheet = .asking(title: stored.titleInTheField)
            }
        }
    }

    func answerSaveSheet(_ answer: SaveSheetAnswer) {
        if case .asking = sheet {
            sheet = .answered(answer)
        }
    }

    func dismissSaveSheet() {
        sheet = .hidden
    }

    func leave(now: Date) async throws -> LeftOn {
        try await changes.run { storage in
            guard
                case .apply(let change) = LeavingWrite(
                    self.screen, over: self.stored, answer: self.sheet.outcome, now: now)
            else {
                return .nothingToShow
            }
            try await self.apply(change, to: storage)
            let left: LeftOn =
                if case .stored(let note) = self.stored, !note.isDraft { .savedNote(note.id) } else { .nothingToShow }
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
            guard let note = try await fetch(storage) else {
                return none
            }
            self.show(note, caretAt: caret(note))
            return shown(note)
        }
    }

    private func show(_ note: Note, caretAt caret: String.Index) {
        stored = .stored(note)
        text = note.text
        selection = TextSelection(insertionPoint: caret)
    }

    private func showBlank() {
        stored = .notYet
        text = ""
        selection = nil
    }

    private func writeText(now: Date, to storage: any NoteStorage) async throws {
        try await apply(
            TextChange(storing: screen, over: stored, now: now, newID: NoteID(rawValue: UUID())), to: storage)
    }

    private func apply(_ change: TextChange, to storage: any NoteStorage) async throws {
        switch change {
        case .nothing:
            return
        case .store(let note):
            try await storage.save(note)
            stored = .stored(note)
        case .save(let note):
            try await TimedOperation.noteSave.measure { try await storage.save(note) }
            stored = .stored(note)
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
        content == .blank ? .erased(lastText: lastText) : .typed(text, caret: caret)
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
    case asking(title: String)
    case answered(SaveSheetAnswer)

    var outcome: SaveSheetOutcome {
        if case .answered(let answer) = self { .answered(answer) } else { .unanswered }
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
}

enum Leaving: Equatable {
    case free
    case held
}
