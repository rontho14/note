import Foundation
import NoteCore
import NoteTelemetry
import Observation
import SwiftUI

/// The note on the write screen and its stored copy. `TextChange` decides what each store does, and `LeavingWrite`
/// what a swipe toward notes does; this model carries them out, one change at a time.
@Observable
final class WriteModel {
    var text = "" {
        didSet {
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
    /// Whether a swipe toward notes leaves write or is held because write holds text never saved, so it asks first.
    /// It changes only when the text turns empty or not, or the note on screen changes, so a view that reads it isn't
    /// redrawn on every keystroke.
    private(set) var leaving = Leaving.free
    /// Whether write holds anything but whitespace. Like `leaving`, it changes only when that does, so a view that
    /// reads it isn't redrawn on every keystroke.
    private(set) var content = WriteContent.blank
    /// The save sheet: up while raised and not yet answered, with the title its field starts from, or down.
    var saveSheet: TitleSheetState {
        if case .asking(let title) = sheet { .up(title: title) } else { .down }
    }
    /// The note on write as view draws it: blank, the text plain until `buildPage()` has built its page, or the page.
    /// A page built for other text, or under another title, is never drawn.
    var page: ViewPage {
        if content == .blank {
            return .blank
        }
        let source = source
        if case .built(let page) = build, build.isFor(source) {
            return .built(page)
        }
        return .plain(text: source.text)
    }

    /// Whether the app is in the foreground, or when it was last left.
    private var away = AppAway.here
    /// The last page build for view, which `page` draws only while it still matches write's source.
    private var build = PageBuild.notStarted
    /// The stored note the text on screen belongs to, as last stored.
    private var stored = StoredNote.notYet {
        didSet { refreshHoldsLeaving() }
    }
    /// The last value of `text` that wasn't empty, kept as it is typed, so a saved note erased before the pause that
    /// stores it goes to the trash with all of its text. A stored note's text was on screen, so this is always its
    /// latest text.
    private var lastText = ""
    /// The save sheet over the stored draft: hidden, asking, or answered and waiting for leaving write to carry the
    /// answer out. The text can't change while it is up, so the stored draft is the one it was raised for.
    private var sheet = SaveSheetState.hidden
    /// Every load, store and return waits in it for the change before it.
    private let changes: NoteChanges

    init(changes: NoteChanges) {
        self.changes = changes
    }

    /// Shows the most recent note with unsaved edits modified inside the reopen window, with its caret, if there is
    /// one.
    func loadRecentUnsavedNote(now: Date) async throws {
        _ = try await showIfFound(
            caretAt: { _, note in note.cursorIndex },
            { try await $0.mostRecentUnsavedNote(modifiedAfter: Reopening.cutoff(now: now)) })
    }

    /// Stores the text and caret, or deletes a draft or trashes a saved note once its text is empty, as `TextChange`
    /// decides.
    func storeText(now: Date) async throws {
        try await changes.run { try await self.writeText(now: now, to: $0) }
    }

    /// Shows the note `id`, and says what it was. A draft keeps its caret, to go on writing. A saved note opens to be
    /// read, from its top, so its caret goes to the start. A note that is gone leaves the screen as it was.
    func open(id: NoteID) async throws -> Opened {
        try await showIfFound(
            caretAt: { opened, note in opened == .savedNote ? note.text.startIndex : note.cursorIndex },
            { try await $0.note(id: id) })
    }

    /// Notes when the app goes to the background, which the reopen window on return runs from, and stores the text,
    /// in one change, so a return queued before it can't read or reset the time it notes.
    func storeOnLeavingTheApp(now: Date) async throws {
        try await changes.run { storage in
            self.away = .leftAt(now)
            try await self.writeText(now: now, to: storage)
        }
    }

    /// Keeps the note on screen when the app was left inside the reopen window or the save sheet is up for it, and
    /// otherwise starts a blank note. The note stays stored either way.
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

    /// The row of view's page that write's caret is on, which view scrolls to as it comes to rest. Before the page is
    /// built, the first row.
    var viewRowAtCaret: Int {
        if case .built(let page) = page { page.row(at: caret) } else { 0 }
    }

    /// Takes write's place back from view as the strip leaves it: the caret stays when view showed its line, and
    /// otherwise goes to the start of the first line view showed.
    func returnFromView(showing shownRows: Range<Int>) {
        guard case .built(let page) = page else {
            return
        }
        let place = page.caret(caret, afterShowing: shownRows)
        if place != caret {
            selection = TextSelection(insertionPoint: place)
        }
    }

    /// Builds the page view draws from the text on write and its title, off the main actor, so it is ready before a flick
    /// lands on view. A build already done or running for write's source is left as it is. Nothing is stored.
    func buildPage() async {
        let source = source
        guard !build.isFor(source) else {
            return
        }
        build = .building(source)
        let page = await Self.page(from: source)
        if build.isFor(source) {
            build = .built(page)
        }
    }

    /// What view's page is built from: the text on write and the stored note's title.
    private var source: PageSource {
        PageSource(text: text, title: stored.title)
    }

    @concurrent private static func page(from source: PageSource) async -> Page {
        PageBuildMeasurement.measure { Page(source) }
    }

    /// Stores the text typed since the last pause, so the sheet always has a stored draft under it, then raises the
    /// save sheet.
    func askToSave(now: Date) async throws {
        try await changes.run {
            try await self.writeText(now: now, to: $0)
            if case .stored(let stored) = self.stored {
                self.sheet = .asking(title: stored.titleInTheField)
            }
        }
    }

    /// Lowers the sheet with its Save or Delete, which leaving write then carries out. Only the first answer of a sheet
    /// counts, so a second tap can't act on a blank write.
    func answerSaveSheet(_ answer: SaveSheetAnswer) {
        if case .asking = sheet {
            sheet = .answered(answer)
        }
    }

    /// Lowers the save sheet with nothing saved, so the note stays a draft on write.
    func dismissSaveSheet() {
        sheet = .hidden
    }

    /// Leaving write for notes: stores the change `LeavingWrite` decides, then blanks write, and returns what write was
    /// left on. A saved note, one just saved or one with nothing new to save, is what the list shows. Text never saved
    /// is held on write until the sheet is answered, so it stays as it is.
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

    /// Shows the note `fetch` finds, after every earlier change, and says what it showed. Finding none leaves the
    /// screen as it was. `caretAt` says where the found note's caret goes, given what it is.
    private func showIfFound(
        caretAt caret: @escaping (Opened, Note) -> String.Index,
        _ fetch: @escaping (any NoteStorage) async throws -> Note?
    ) async throws -> Opened {
        try await changes.run { storage in
            guard let note = try await fetch(storage) else {
                return .nothing
            }
            let opened = Opened(note)
            self.show(note, caretAt: caret(opened, note))
            return opened
        }
    }

    /// Puts `note` on screen with the caret at `caret`.
    private func show(_ note: Note, caretAt caret: String.Index) {
        stored = .stored(note)
        text = note.text
        selection = TextSelection(insertionPoint: caret)
    }

    /// Puts a blank note on screen, which the next store of text that isn't empty creates.
    private func showBlank() {
        stored = .notYet
        text = ""
        selection = nil
    }

    private func writeText(now: Date, to storage: any NoteStorage) async throws {
        try await apply(
            TextChange(storing: screen, over: stored, now: now, newID: NoteID(rawValue: UUID())), to: storage)
    }

    /// Carries `change` out against the store and keeps `stored` in step with it.
    private func apply(_ change: TextChange, to storage: any NoteStorage) async throws {
        switch change {
        case .nothing:
            return
        case .store(let note):
            try await storage.save(note)
            stored = .stored(note)
        case .save(let note):
            try await SaveMeasurement.measure { try await storage.save(note) }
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

    /// Where typing would continue: the end of the selection, or the end of the text when nothing is selected.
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

/// The save sheet's state over the draft on write.
private enum SaveSheetState: Equatable {
    case hidden
    /// Raised over the stored draft, offering `title`: the draft's title as stored, given when it was renamed in the
    /// notes list, or nothing.
    case asking(title: String)
    case answered(SaveSheetAnswer)

    /// Whether the sheet was answered, for leaving write to carry out.
    var outcome: SaveSheetOutcome {
        if case .answered(let answer) = self { .answered(answer) } else { .unanswered }
    }
}

/// What view draws for the note on write.
enum ViewPage {
    /// Write holds nothing but whitespace.
    case blank
    /// The text with no shape, while no page built for it exists.
    case plain(text: String)
    case built(Page)
}

/// The state of building view's page.
private enum PageBuild {
    case notStarted
    case building(PageSource)
    case built(Page)

    /// Whether the build, running or done, is for `source`.
    func isFor(_ source: PageSource) -> Bool {
        switch self {
        case .notStarted: false
        case .building(let building): building.matches(source)
        case .built(let page): page.source.matches(source)
        }
    }
}

/// Whether write holds anything but whitespace.
enum WriteContent: Equatable {
    case blank
    case written
}

/// What showing a note on write found: a saved note, a draft, or nothing. Only opening from the list acts on it, to
/// pick the page to move to; launch's reopen has no page to pick.
enum Opened: Equatable {
    case savedNote
    case draft
    /// The note was gone, so write is as it was.
    case nothing

    init(_ note: Note) {
        self = note.isDraft ? .draft : .savedNote
    }
}

/// Whether the app is in the foreground, or when it last went to the background.
private enum AppAway {
    case here
    case leftAt(Date)
}

/// What leaving write was left on.
enum LeftOn: Equatable {
    /// A saved note, just saved or with nothing new to save, which the list shows.
    case savedNote(NoteID)
    /// A draft trashed, erased text or nothing stored: the list has no note to show.
    case nothingToShow
}

/// Whether a swipe off the last screen of the strip leaves it, or is held there so the screen can ask first.
enum Leaving: Equatable {
    case free
    case held
}
