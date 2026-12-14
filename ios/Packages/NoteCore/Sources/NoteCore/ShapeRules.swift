enum ShapeRules {
    static let shortLength = 40
    static let listLength = 3
    static let headingWords = 6

    static func lines(of text: String) -> [ShapedLine] {
        let lines = splitLines(text)
        var kinds = [ShapedLine.Kind](repeating: .blank, count: lines.count)
        let blocks = lines.split(whereSeparator: \.isBlank)
        for (number, block) in blocks.enumerated() {
            for (index, kind) in zip(block.indices, Self.kinds(of: block, isFollowed: number < blocks.count - 1)) {
                kinds[index] = .written(kind)
            }
        }
        return zip(lines, kinds).map { ShapedLine(kind: $1, range: $0.range) }
    }

    private static func splitLines(_ text: String) -> [Line] {
        var lines: [Line] = []
        var start = text.startIndex
        while true {
            let end = text[start...].firstIndex(where: \.isNewline) ?? text.endIndex
            let next = end == text.endIndex ? end : text.index(after: end)
            lines.append(Line(text: text, range: start..<end))
            guard end < text.endIndex else {
                return lines
            }
            start = next
        }
    }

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

    private struct Line {
        let range: Range<String.Index>
        let trimmed: Substring

        init(text: String, range: Range<String.Index>) {
            self.range = range
            let content = text[range]
            let start = content.firstIndex { !$0.isWhitespace } ?? content.endIndex
            let end = content.lastIndex { !$0.isWhitespace }.map(content.index(after:)) ?? start
            trimmed = content[start..<end]
        }

        var isBlank: Bool { trimmed.isEmpty }
        var isShort: Bool { trimmed.count <= ShapeRules.shortLength }
        var isLabel: Bool { trimmed.last == ":" }
        var isListCandidate: Bool { isShort && !isLabel }
        var hasHeadingShape: Bool {
            isListCandidate && trimmed.split(whereSeparator: \.isWhitespace).count <= ShapeRules.headingWords
                && !(trimmed.last.map(".,;!?".contains) ?? false)
        }
        var canSitUnderHeading: Bool { !isShort || isLabel }
    }
}
