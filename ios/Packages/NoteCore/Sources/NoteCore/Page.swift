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
        /// The line's text in order: plain words, and the detected items in it, each cut to its part inside the line,
        /// so an address over two lines is underlined on both and opens the same place from either.
        public let parts: [Part]
    }

    public enum Part: Sendable, Equatable {
        case words(Range<String.Index>)
        /// A detected item's part inside the line, and the URL that opens the whole item.
        case item(Range<String.Index>, URL)
    }

    /// The text and title the page was built from.
    public let source: PageSource
    /// The text's lines in order, with no gap before the first line or after the last.
    public let rows: [Row]

    public var text: String { source.text }
    public var title: String? { source.title }

    public init(_ source: PageSource) {
        self.source = source
        let items = DetectedItem.items(in: source.text)
        var rows: [Row] = []
        for line in ShapeRules.lines(of: source.text) {
            switch line.kind {
            case .blank:
                if case .line(let above) = rows.last, above.kind != .heading {
                    rows.append(.gap)
                }
            case .written(let kind):
                rows.append(.line(Line(kind: kind, parts: Self.parts(of: line.range, in: items))))
            }
        }
        if rows.last == .gap {
            rows.removeLast()
        }
        self.rows = rows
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
