import Foundation
import NoteCore

public enum AccessibilityID {
    public static let write = "write"
    public static let writeText = "write.text"
    public static let view = "view"
    public static let viewTitle = "view.title"
    public static let viewHeading = "view.heading"
    public static let viewLabel = "view.label"
    public static let viewItem = "view.item"
    public static let viewText = "view.text"
    public static let viewBlank = "view.blank"
    public static let notes = "notes"
    public static let notesEmpty = "notes.empty"
    public static let notesRowPrefix = "notes.row."
    public static let notesRename = "notes.rename"
    public static let notesMove = "notes.move"
    public static let notesDelete = "notes.delete"
    public static let notesUndo = "notes.undo"
    public static let notesSearch = "notes.search"
    public static let notesResultPrefix = "notes.result."
    public static let notesNoMatch = "notes.nomatch"
    public static let notesMore = "notes.more"
    public static let notesCloseMatch = "notes.closematch"
    public static let drawers = "drawers"
    public static let drawersUnsorted = "drawers.unsorted"
    public static let drawersRowPrefix = "drawers.row."
    public static let drawersNotePrefix = "drawers.note."
    public static let drawersEmpty = "drawers.empty"
    public static let drawersName = "drawers.name"
    public static let drawersAdd = "drawers.add"
    public static let drawersRename = "drawers.rename"
    public static let drawersDelete = "drawers.delete"
    public static let deletion = "deletion"
    public static let deletionCancel = "deletion.cancel"
    public static let deletionConfirm = "deletion.confirm"
    public static let drawersTrash = "drawers.trash"
    public static let trash = "trash"
    public static let trashEmpty = "trash.empty"
    public static let trashRowPrefix = "trash.row."
    public static let trashRestorePrefix = "trash.restore."
    public static let save = SheetID("save")
    public static let saveDelete = "save.delete"
    public static let saveUnsorted = "save.unsorted"
    public static let saveDrawerPrefix = "save.drawer."
    public static let saveAdd = "save.add"
    public static let saveName = "save.name"
    public static let move = "move"
    public static let moveUnsorted = "move.unsorted"
    public static let moveDrawerPrefix = "move.drawer."
    public static let rename = SheetID("rename")
    public static let footer = "footer"
    public static let footerDrawers = "footer.drawers"
    public static let footerNotes = "footer.notes"
    public static let footerWrite = "footer.write"
    public static let notice = "notice"
    public static let noticeText = "notice.text"
    public static let noticeAction = "notice.action"
    public static let unopened = "unopened"
    public static let unopenedText = "unopened.text"
    public static let unopenedRetry = "unopened.retry"
    public static let unopenedShare = "unopened.share"

    static func notesRow(_ id: NoteID) -> String {
        notesRowPrefix + id.rawValue.uuidString
    }

    static func notesResult(_ id: NoteID) -> String {
        notesResultPrefix + id.rawValue.uuidString
    }

    static func drawersRow(_ id: DrawerID) -> String {
        drawersRowPrefix + id.rawValue.uuidString
    }

    static func drawersNote(_ id: NoteID) -> String {
        drawersNotePrefix + id.rawValue.uuidString
    }

    static func saveDrawer(_ drawer: NoteDrawer) -> String {
        switch drawer {
        case .unsorted: saveUnsorted
        case .drawer(let id): saveDrawerPrefix + id.rawValue.uuidString
        }
    }

    static func moveDrawer(_ drawer: NoteDrawer) -> String {
        switch drawer {
        case .unsorted: moveUnsorted
        case .drawer(let id): moveDrawerPrefix + id.rawValue.uuidString
        }
    }

    static func trashRow(_ id: NoteID) -> String {
        trashRowPrefix + id.rawValue.uuidString
    }

    static func trashRestore(_ id: NoteID) -> String {
        trashRestorePrefix + id.rawValue.uuidString
    }
}

public struct SheetID: Sendable {
    public let sheet: String

    init(_ sheet: String) {
        self.sheet = sheet
    }

    public var title: String { "\(sheet).title" }
    public var confirm: String { "\(sheet).confirm" }
    public var scrim: String { "\(sheet).scrim" }
}
