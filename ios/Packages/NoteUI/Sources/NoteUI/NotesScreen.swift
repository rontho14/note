import NoteCore
import SwiftUI

struct NotesScreen: View {
    let model: NotesModel
    @Bindable var search: SearchModel
    let place: StripPlace
    let onOpen: (NoteID) -> Void
    let onOpenResult: (SearchResult) -> Void

    @FocusState private var searching: Bool
    @Environment(StoreTrouble.self) private var trouble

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
            if case .shown(let trashed) = model.undoable {
                UndoPill(
                    onUndo: { trouble.startTap(.changing) { try await model.undo(trashed) } },
                    onReadStart: model.holdUndo, onReadEnd: model.releaseUndo)
            }
        }
        .animation(.easeOut, value: model.undoable)
        .onChange(of: search.typed) {
            model.dismissUndo()
            trouble.startUpkeep(.search) { try await search.readResults() }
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
        .task { await trouble.runUpkeep(.list) { try await model.follow() } }
    }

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
                                trouble.startTap(.opening) { try await model.startRenaming(summary.id) }
                            }
                            .accessibilityIdentifier(AccessibilityID.notesRename)
                            Button("Move to drawer", systemImage: "cabinet") {
                                trouble.startTap(.opening) { try await model.startMoving(summary.id) }
                            }
                            .accessibilityIdentifier(AccessibilityID.notesMove)
                            Button("Delete", systemImage: "trash") {
                                trouble.startTap(.changing) { try await model.moveToTrash(summary.id, now: .now) }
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

    private func messageRow(_ text: String, identifier: String) -> some View {
        AsideText(text)
            .padding(.vertical, ListLayout.rowPadding)
            .accessibilityIdentifier(identifier)
            .notesListRow(background: Color.clear)
            .listRowSeparator(.hidden)
    }

    private func rowButton(action: @escaping () -> Void, @ViewBuilder label: () -> some View) -> some View {
        Button(action: action) {
            label()
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func message(_ text: String, identifier: String) -> some View {
        AsideText(text)
            .padding(.horizontal, ListLayout.side)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .accessibilityIdentifier(identifier)
    }
}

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

private enum ListScroll {
    case atTop
    case moved
}

extension View {
    fileprivate func notesListRow(background: Color) -> some View {
        listRowInsets(Layout.rowInsets)
            .listRowBackground(background)
            .listRowSeparatorTint(Palette.hairline)
    }
}

private enum Layout {
    static let rowInsets = EdgeInsets(top: 0, leading: ListLayout.side, bottom: 0, trailing: ListLayout.side)
    static let underSearchBar: CGFloat = 16
}
