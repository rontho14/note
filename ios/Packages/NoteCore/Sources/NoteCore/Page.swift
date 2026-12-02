public import Foundation

/// A note as view draws it: its title, and the rows of its text, each a written line or the gap a run of blank lines
/// leaves.
public struct Page: Sendable {
    public enum Row: Sendable, Equatable {
        case line(Line)
        /// One or more blank lines between two lines. Under a heading the heading's own space stands in for it, so
        /// there it isn't a row.
        case gap
    }

    /// A line that isn't blank.
    public struct Line: Sendable, Equatable {
        public let kind: WrittenKind
        /// Where the line is in `text`, without its line break.
        public let range: Range<String.Index>
        /// The line's text in order: plain words, and the detected items in it, each cut to its part inside the line,
        /// so an address over two lines is underlined on both and opens the same place from either.
        public let parts: [Part]
    }

    public enum Part: Sendable, Equatable {
        case words(Range<String.Index>)
        /// A detected item's part inside the line, and the URL that opens the whole item.
        case item(Range<String.Index>, URL)
    }

    /// The note's text, which the rows' ranges are in.
    public let text: String
    /// The note's title, kept as typed, or none.
    public let title: String?
    /// The text's lines in order, with no gap before the first line or after the last.
    public let rows: [Row]

    public init(text: String, title: String?) {
        self.text = text
        self.title = title
        let items = DetectedItem.items(in: text)
        var rows: [Row] = []
        for line in ShapeRules.lines(of: text) {
            switch line.kind {
            case .blank:
                if case .line(let above) = rows.last, above.kind != .heading {
                    rows.append(.gap)
                }
            case .written(let kind):
                rows.append(.line(Line(kind: kind, range: line.range, parts: Self.parts(of: line.range, in: items))))
            }
        }
        if rows.last == .gap {
            rows.removeLast()
        }
        self.rows = rows
    }

    /// The row of the line `caret` is on. A caret on a blank line is in the row of the written line above it, and one
    /// before every written line is in the first row.
    public func row(at caret: String.Index) -> Int {
        rows.indices.last { index in
            if case .line(let line) = rows[index] { line.range.lowerBound <= caret } else { false }
        } ?? 0
    }

    /// Where write's caret goes after view showed `shownRows`: it stays when its row was shown, and otherwise moves to
    /// the start of the first line shown, so write opens on the lines view was showing. With no rows shown, it stays.
    public func caret(_ caret: String.Index, afterShowing shownRows: Range<Int>) -> String.Index {
        guard !shownRows.contains(row(at: caret)) else {
            return caret
        }
        for index in shownRows {
            if case .line(let line) = rows[index] {
                return line.range.lowerBound
            }
        }
        return caret
    }

    /// The line at `range` as plain words around the parts of `items` inside it, so the parts run from the line's
    /// start to its end. `items` are in order through the whole text.
    private static func parts(of range: Range<String.Index>, in items: [DetectedItem]) -> [Part] {
        var parts: [Part] = []
        var start = range.lowerBound
        for item in items where item.range.overlaps(range) {
            let inLine = item.range.clamped(to: range)
            if start < inLine.lowerBound {
                parts.append(.words(start..<inLine.lowerBound))
            }
            parts.append(.item(inLine, item.url))
            start = inLine.upperBound
        }
        if start < range.upperBound {
            parts.append(.words(start..<range.upperBound))
        }
        return parts
    }
}
