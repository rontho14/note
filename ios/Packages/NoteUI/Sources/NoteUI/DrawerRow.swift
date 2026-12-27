import Foundation
import NoteCore
import SwiftUI

struct DrawerRow<Name: View>: View {
    let place: DrawerPlace
    let underline: DrawerUnderline
    var height = DrawerRowHeight.onTheScreen
    @ViewBuilder let name: Name

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            if case .numbered(let number) = place {
                Text("\(RomanNumeral.text(for: number)).")
                    .font(Typeface.numeral)
                    .foregroundStyle(Palette.accentText)
                    .lineLimit(1)
                    .minimumScaleFactor(Layout.smallestNumeral)
                    .frame(width: Layout.numeralColumn, alignment: .leading)
            }
            name
        }
        .padding(.leading, leadingSpace)
        .frame(maxWidth: .infinity, minHeight: Layout.line, maxHeight: Layout.line, alignment: .leading)
        .padding(.vertical, height.padding)
        .overlay(alignment: .bottom) {
            switch underline {
            case .hairline: Palette.hairline.frame(height: 1)
            case .aboveItsNotes: EmptyView()
            case .naming: Palette.accent.frame(height: Layout.namingUnderline)
            }
        }
        .contentShape(Rectangle())
    }

    private var leadingSpace: CGFloat {
        switch place {
        case .unsorted: Layout.numeralColumn
        case .numbered: 0
        }
    }
}

struct DrawerCount: View {
    let count: Int

    var body: some View {
        Text(count, format: .number)
            .font(Typeface.count)
            .foregroundStyle(Palette.second)
    }
}

struct DrawerNoteRow: View {
    let note: NoteSummary
    let now: Date

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Layout.dateGap) {
            NoteMainLine(summary: note, type: .inADrawer)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
            RowDate(date: note.modifiedAt, now: now)
                .fixedSize()
        }
        .lineLimit(1)
        .insideADrawer()
    }
}

struct EmptyDrawerRow: View {
    var body: some View {
        AsideText("No notes yet.")
            .insideADrawer()
    }
}

struct DrawerEnd: View {
    var body: some View {
        Palette.hairline
            .frame(height: 1)
            .padding(.top, Layout.underTheNotes)
    }
}

extension View {
    fileprivate func insideADrawer() -> some View {
        padding(.leading, Layout.numeralColumn)
            .frame(maxWidth: .infinity, minHeight: Layout.note, maxHeight: Layout.note, alignment: .leading)
            .contentShape(Rectangle())
    }
}

enum DrawerPlace {
    case unsorted
    case numbered(Int)
}

enum DrawerUnderline {
    case hairline
    case aboveItsNotes
    case naming
}

enum DrawerRowHeight {
    case onTheScreen
    case inASheet

    fileprivate var padding: CGFloat {
        switch self {
        case .onTheScreen: 8
        case .inASheet: 4
        }
    }
}

private enum Layout {
    static let numeralColumn: CGFloat = 36
    static let line: CGFloat = 40
    static let note: CGFloat = 36
    static let dateGap: CGFloat = 12
    static let underTheNotes: CGFloat = 8
    static let namingUnderline: CGFloat = 1.5
    static let smallestNumeral: CGFloat = 0.5
}
