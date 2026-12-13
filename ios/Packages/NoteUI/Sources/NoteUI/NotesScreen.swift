import NoteCore
import SwiftUI

/// Every note, newest first, following the store as it changes, under the search bar. Tapping one opens it, and holding
/// one offers to rename or delete it. The note just saved is tinted for a moment, and the list scrolls to it once its
/// row is there. After a delete, a pill at the bottom offers Undo for a moment. Typing in the bar shows the notes that
/// match in place of the list, and tapping one opens it on write at its match.
struct NotesScreen: View {
    let model: NotesModel
    @Bindable var search: SearchModel
    /// Whether the strip rests on notes. Leaving takes the Undo pill away and empties the bar.
    let place: StripPlace
    let onOpen: (NoteID) -> Void
    let onOpenResult: (SearchResult) -> Void

    @FocusState private var searching: Bool

    var body: some View {
        VStack(spacing: 0) {
            SearchBar(typed: $search.typed, focused: $searching)
                .padding(.horizontal, ListLayout.side)
                .padding(.top, ListLayout.contentTop)
                .padding(.bottom, Layout.underSearchBar)
            TimelineView(.everyMinute) { context in
                listArea(now: context.date)
            }
        }
        .ignoresSafeArea(.container, edges: .top)
        .overlay(alignment: .bottom) {
            if case .shown = model.undoable {
                UndoPill(
                    onUndo: { startNotesChange { try await model.undo() } },
                    onReadStart: model.holdUndo, onReadEnd: model.releaseUndo)
            }
        }
        .animation(.easeOut, value: model.undoable)
        .onChange(of: search.typed) {
            model.dismissUndo()
            startNotesChange { try await search.readResults() }
        }
        .onChange(of: place) { _, place in
            if place == .away {
                model.dismissUndo()
                searching = false
                search.emptyField()
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.notes)
        .task { await stoppingTheAppOnFailure { try await model.follow() } }
    }

    /// The list, or while the bar holds words, the notes that match them, with dates as of `now`.
    @ViewBuilder private func listArea(now: Date) -> some View {
        switch search.shown {
        case .off:
            list(now: now)
        case .reading:
            Color.clear
        case .noMatch:
            message("No notes match.", identifier: AccessibilityID.notesNoMatch)
        case .found(let results):
            resultList(results, now: now)
        }
    }

    @ViewBuilder private func list(now: Date) -> some View {
        switch model.summaries {
        case .reading:
            Color.clear
        case .read(let summaries) where summaries.isEmpty:
            message("No notes yet.", identifier: AccessibilityID.notesEmpty)
        case .read(let summaries):
            ScrollViewReader { list in
                UnderBarList {
                    ForEach(summaries) { summary in
                        rowButton {
                            onOpen(summary.id)
                        } label: {
                            DatedRow(date: summary.modifiedAt, now: now, lines: NoteLines(summary: summary))
                        }
                        .contextMenu {
                            Button("Rename", systemImage: "pencil") {
                                startNotesChange { try await model.startRenaming(summary.id) }
                            }
                            .accessibilityIdentifier(AccessibilityID.notesRename)
                            Button("Delete", systemImage: "trash") {
                                startNotesChange { try await model.moveToTrash(summary.id, now: .now) }
                            }
                            .accessibilityIdentifier(AccessibilityID.notesDelete)
                        }
                        .accessibilityIdentifier(AccessibilityID.notesRow(summary.id))
                        .notesListRow(
                            background: model.justSaved == .shown(summary.id) ? Palette.justSaved : Color.clear)
                    }
                }
                .animation(.easeOut, value: model.justSaved)
                .onChange(of: model.justSavedRow) { _, saved in
                    if case .shown(let saved) = saved {
                        withAnimation { list.scrollTo(saved) }
                    }
                }
            }
        }
    }

    /// The notes `results` holds, newest first, under `close match` when close words found them, and a last row when
    /// the limit cut them. Results have no hold menu.
    private func resultList(_ results: SearchResults, now: Date) -> some View {
        UnderBarList {
            if results.match == .close {
                messageRow("close match", identifier: AccessibilityID.notesCloseMatch)
                    .accessibilityAddTraits(.isHeader)
            }
            ForEach(results.found) { result in
                rowButton {
                    onOpenResult(result)
                } label: {
                    SearchResultRow(result: result, now: now)
                }
                .accessibilityLabel(result.spoken)
                .accessibilityIdentifier(AccessibilityID.notesResult(result.id))
                .notesListRow(background: Color.clear)
            }
            if results.extent == .cutAtTheLimit {
                messageRow("More notes match. Type more to narrow.", identifier: AccessibilityID.notesMore)
            }
        }
    }

    /// `text` as a row of a list under the bar, in italic in the second color, with no hairline under it.
    private func messageRow(_ text: String, identifier: String) -> some View {
        Text(text)
            .font(Typeface.preview)
            .foregroundStyle(Palette.second)
            .padding(.vertical, ListLayout.rowPadding)
            .accessibilityIdentifier(identifier)
            .notesListRow(background: Color.clear)
            .listRowSeparator(.hidden)
    }

    /// A row that runs `action` when tapped anywhere across it.
    private func rowButton(action: @escaping () -> Void, @ViewBuilder label: () -> some View) -> some View {
        Button(action: action) {
            label()
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// `text` in italic in the second color, where the list's first row would be.
    private func message(_ text: String, identifier: String) -> some View {
        Text(text)
            .font(Typeface.preview)
            .foregroundStyle(Palette.second)
            .padding(.horizontal, ListLayout.side)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .accessibilityIdentifier(identifier)
    }
}

/// A list under the search bar as the notes screen draws it: plain, on paper, taking the keyboard down when it
/// scrolls, with a hairline along its top once it has moved. Each list keeps its own scroll, so a list or message that
/// takes its place starts without the hairline.
private struct UnderBarList<Content: View>: View {
    @ViewBuilder let content: Content
    @State private var scroll = ListScroll.atTop

    var body: some View {
        List {
            content
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .scrollDismissesKeyboard(.immediately)
        .onScrollGeometryChange(for: ListScroll.self) { geometry in
            geometry.contentOffset.y + geometry.contentInsets.top > 0 ? .moved : .atTop
        } action: { _, moved in
            scroll = moved
        }
        .overlay(alignment: .top) {
            if scroll == .moved {
                Palette.hairline.frame(height: 1)
            }
        }
    }
}

/// Whether a list is at its top or has moved.
private enum ListScroll {
    case atTop
    case moved
}

extension View {
    /// A row of a list under the search bar, inset to the screen's sides, on `background`, over a hairline.
    fileprivate func notesListRow(background: Color) -> some View {
        listRowInsets(Layout.rowInsets)
            .listRowBackground(background)
            .listRowSeparatorTint(Palette.hairline)
    }
}

/// DESIGN.md's Notes numbers for the list under the bar.
private enum Layout {
    static let rowInsets = EdgeInsets(top: 0, leading: ListLayout.side, bottom: 0, trailing: ListLayout.side)
    static let underSearchBar: CGFloat = 16
}
