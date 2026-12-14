public import Foundation

public struct Page: Sendable {
    public enum Row: Sendable, Equatable {
        case line(Line)
        case gap
    }

    public struct Line: Sendable, Equatable {
        public let kind: WrittenKind
        public let range: Range<String.Index>
        public let parts: [Part]
    }

    public enum Part: Sendable, Equatable {
        case words(Range<String.Index>)
        case item(Range<String.Index>, URL)
    }

    public let text: String
    public let title: String?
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

    public func row(at caret: String.Index) -> Int {
        rows.indices.last { index in
            if case .line(let line) = rows[index] { line.range.lowerBound <= caret } else { false }
        } ?? 0
    }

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
