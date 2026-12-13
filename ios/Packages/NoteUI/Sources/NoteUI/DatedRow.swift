import Foundation
import NoteCore
import SwiftUI

/// A row of the notes list or its search results: the date column, then the note's `lines`. Every row is the same
/// height, so a long list doesn't jump as it scrolls.
struct DatedRow<Main: View, Under: View>: View {
    let date: Date
    let now: Date
    let lines: NoteLines<Main, Under>

    var body: some View {
        HStack(alignment: .top, spacing: Layout.columnGap) {
            Text(ListDate.text(for: date, now: now, calendar: RowCalendar.calendar))
                .font(Typeface.date)
                .foregroundStyle(Palette.second)
                .frame(width: Layout.dateColumn, height: NoteLinesLayout.main, alignment: .leading)
            lines
        }
        .padding(.vertical, ListLayout.rowPadding)
        .frame(height: ListLayout.rowPadding + NoteLinesLayout.height + ListLayout.rowPadding)
    }
}

/// DESIGN.md's Notes numbers.
private enum Layout {
    static let dateColumn: CGFloat = 54
    static let columnGap: CGFloat = 12
}

/// The calendar a row's date is counted in.
private enum RowCalendar {
    /// Days and years as the iPhone counts them where it is, with the Gregorian calendar the month names belong to.
    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .autoupdatingCurrent
        return calendar
    }()
}
