/// A note as view draws it: its title, and the rows of its text, each a written line or the gap a run of blank lines
/// leaves.
public struct Page: Sendable {
    public enum Row: Sendable, Equatable {
        /// A line that isn't blank, and its range in `text` without its line break.
        case line(WrittenKind, Range<String.Index>)
        /// One or more blank lines between two lines. Under a heading the heading's own space stands in for it, so
        /// there it isn't a row.
        case gap
    }

    /// The text and title the page was built from.
    public let source: PageSource
    /// The text's lines in order, with no gap before the first line or after the last.
    public let rows: [Row]

    public var text: String { source.text }
    public var title: String? { source.title }

    public init(_ source: PageSource) {
        self.source = source
        var rows: [Row] = []
        for line in ShapeRules.lines(of: source.text) {
            switch line.kind {
            case .blank:
                if case .line(let kind, _) = rows.last, kind != .heading {
                    rows.append(.gap)
                }
            case .written(let kind):
                rows.append(.line(kind, line.range))
            }
        }
        if rows.last == .gap {
            rows.removeLast()
        }
        self.rows = rows
    }
}
