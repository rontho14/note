import Foundation
import NoteCore
import SwiftUI

struct DatedRow<Main: View, Under: View>: View {
    let date: Date
    let now: Date
    let lines: NoteLines<Main, Under>

    var body: some View {
        HStack(alignment: .top, spacing: Layout.columnGap) {
            RowDate(date: date, now: now)
                .frame(width: Layout.dateColumn, height: NoteLinesLayout.main, alignment: .leading)
            lines
        }
        .padding(.vertical, ListLayout.rowPadding)
        .frame(height: ListLayout.rowPadding + NoteLinesLayout.height + ListLayout.rowPadding)
    }
}

struct RowDate: View {
    let date: Date
    let now: Date

    var body: some View {
        Text(ListDate.text(for: date, now: now, calendar: RowCalendar.calendar))
            .font(Typeface.date)
            .foregroundStyle(Palette.second)
    }
}

private enum Layout {
    static let dateColumn: CGFloat = 54
    static let columnGap: CGFloat = 12
}

private enum RowCalendar {
    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .autoupdatingCurrent
        return calendar
    }()
}
