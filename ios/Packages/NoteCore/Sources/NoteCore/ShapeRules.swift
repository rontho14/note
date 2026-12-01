/// The fixed rules that give each line of a note a kind from the shape of the text, with no symbols typed and no model.
/// A block is a run of lines that aren't blank. Each line takes the first rule that claims it:
///
/// 1. A line ending in a colon is a label.
/// 2. A run of short lines that aren't labels is a list when a label sits directly above it, or when it has at least
///    `listLength` lines.
/// 3. A line with a heading's shape is a heading when it opens a block and a paragraph line or a label sits under it,
///    or when it is the whole block and another block follows it.
/// 4. Any other line is plain text, because a missed heading goes unnoticed and a wrong one is irritating.
public enum ShapeRules {
    /// The most characters a short line has, leaving out its leading and trailing whitespace.
    static let shortLength = 40
    /// The fewest short lines in a row that make a list with no label above it. Two are as likely to be one sentence
    /// broken in two.
    static let listLength = 3
    /// The most words a heading has.
    static let headingWords = 6

    /// Every line of `text`, blank ones included, in order, each with its kind.
    public static func lines(of text: String) -> [ShapedLine] {
        let lines = splitLines(text)
        var kinds = [ShapedLine.Kind](repeating: .blank, count: lines.count)
        let blocks = lines.split(whereSeparator: \.isBlank)
        for (number, block) in blocks.enumerated() {
            for (index, kind) in zip(block.indices, Self.kinds(of: block, isFollowed: number < blocks.count - 1)) {
                kinds[index] = .written(kind)
            }
        }
        return zip(lines, kinds).map { ShapedLine(kind: $1, range: $0.range, breakRange: $0.breakRange) }
    }

    private static func splitLines(_ text: String) -> [Line] {
        var lines: [Line] = []
        var start = text.startIndex
        while true {
            let end = text[start...].firstIndex(where: \.isNewline) ?? text.endIndex
            let next = end == text.endIndex ? end : text.index(after: end)
            lines.append(Line(text: text, range: start..<end, breakRange: end..<next))
            guard end < text.endIndex else {
                return lines
            }
            start = next
        }
    }

    /// The kinds of the lines of one block. `isFollowed` is whether another block comes after it.
    private static func kinds(of block: ArraySlice<Line>, isFollowed: Bool) -> [WrittenKind] {
        var listed = Set<Int>()
        for run in block.indices.split(whereSeparator: { !block[$0].isListCandidate }) {
            let isUnderLabel = run.lowerBound > block.startIndex && block[run.lowerBound - 1].isLabel
            if isUnderLabel || run.count >= listLength {
                listed.formUnion(run)
            }
        }
        return block.indices.map { index in
            if block[index].isLabel {
                .label
            } else if listed.contains(index) {
                .listItem
            } else if index == block.startIndex, opensWithHeading(block, isFollowed: isFollowed) {
                .heading
            } else {
                .text
            }
        }
    }

    /// Whether the block's first line is a heading: it has a heading's shape, and either a paragraph line or a label
    /// sits under it, or it is the whole block and another block follows.
    private static func opensWithHeading(_ block: ArraySlice<Line>, isFollowed: Bool) -> Bool {
        guard block[block.startIndex].hasHeadingShape else {
            return false
        }
        if block.count > 1 {
            return block[block.startIndex + 1].canSitUnderHeading
        } else {
            return isFollowed
        }
    }

    /// One line of the text, its break, and what the rules read of its shape.
    private struct Line {
        let range: Range<String.Index>
        let breakRange: Range<String.Index>
        /// The line without its leading and trailing whitespace.
        let trimmed: Substring

        init(text: String, range: Range<String.Index>, breakRange: Range<String.Index>) {
            self.range = range
            self.breakRange = breakRange
            let content = text[range]
            let start = content.firstIndex { !$0.isWhitespace } ?? content.endIndex
            let end = content.lastIndex { !$0.isWhitespace }.map(content.index(after:)) ?? start
            trimmed = content[start..<end]
        }

        var isBlank: Bool { trimmed.isEmpty }
        var isShort: Bool { trimmed.count <= ShapeRules.shortLength }
        var isLabel: Bool { trimmed.last == ":" }
        /// A short line that isn't a label, which a run of them makes a list item.
        var isListCandidate: Bool { isShort && !isLabel }
        /// Short, not a label, at most `headingWords` words, and not ending like a sentence or a clause.
        var hasHeadingShape: Bool {
            isListCandidate && trimmed.split(whereSeparator: \.isWhitespace).count <= ShapeRules.headingWords
                && !(trimmed.last.map(".,;!?".contains) ?? false)
        }
        /// A paragraph line or a label, which makes a heading-shaped line directly above it a heading.
        var canSitUnderHeading: Bool { !isShort || isLabel }
    }
}
