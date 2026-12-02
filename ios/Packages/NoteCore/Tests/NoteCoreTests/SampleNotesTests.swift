import Foundation
import NoteCore
import Testing

/// Measures the shape rules on the written sample notes. Each sample is a `.txt` file whose lines start with the kind a
/// reader would give them, `h`, `l`, `i` or `t` and a space, and a blank line is left blank.
struct SampleNotesTests {
    static let minimumNotes = 40
    static let minimumTaggedLines = 400
    static let minimumLinesOfEachKind = 30
    static let accuracyFloor = 0.9
    /// A wrong heading is irritating while a missed one goes unnoticed, so headings get the highest floor.
    static let precisionFloors: [(kind: WrittenKind, floor: Double)] = [
        (.heading, 0.95), (.label, 0.9), (.listItem, 0.9),
    ]

    @Test func theSetIsLargeEnoughToMeasure() throws {
        let samples = try Sample.all()
        let tagged = samples.flatMap(\.tagged)

        #expect(samples.count >= Self.minimumNotes)
        #expect(tagged.count >= Self.minimumTaggedLines)
        for kind in [WrittenKind.heading, .label, .listItem, .text] {
            #expect(
                tagged.count { $0.tag == .written(kind) } >= Self.minimumLinesOfEachKind, "too few lines tagged \(kind)"
            )
        }
    }

    @Test func mostLinesGetTheKindTheyAreTaggedWith() throws {
        let tagged = try Sample.all().flatMap(\.tagged)
        let misses = tagged.filter { $0.tag != $0.given }
        let accuracy = Double(tagged.count - misses.count) / Double(tagged.count)

        #expect(accuracy >= Self.accuracyFloor, "accuracy \(accuracy), missed:\n\(Line.report(misses))")
    }

    @Test(arguments: precisionFloors)
    func aKindIsRightOftenEnoughWhenItIsGiven(kind: WrittenKind, floor: Double) throws {
        let given = try Sample.all().flatMap(\.tagged).filter { $0.given == .written(kind) }
        let wrong = given.filter { $0.tag != .written(kind) }
        let precision = given.isEmpty ? 0 : Double(given.count - wrong.count) / Double(given.count)

        #expect(precision >= floor, "\(kind) precision \(precision), wrongly given:\n\(Line.report(wrong))")
    }
}

/// One line of a sample that isn't blank: the kind it is tagged with and the kind the shape rules give it.
private struct Line {
    let place: String
    let tag: ShapedLine.Kind
    let given: ShapedLine.Kind

    static func report(_ lines: [Line]) -> String {
        lines.map { "\($0.place): tagged \($0.tag), given \($0.given)" }.joined(separator: "\n")
    }
}

private struct Sample {
    let tagged: [Line]

    static func all() throws -> [Sample] {
        let files = Bundle.module.urls(forResourcesWithExtension: "txt", subdirectory: "SampleNotes") ?? []
        return try files.sorted { $0.lastPathComponent < $1.lastPathComponent }.map(Sample.init(file:))
    }

    /// Strips each line's tag to rebuild the note byte for byte, keeping its line breaks, then shapes it. The file is
    /// split into lines by the same rules, whose splitting `ShapeRulesTests` pins byte for byte.
    init(file: URL) throws {
        let name = file.lastPathComponent
        let content = try String(contentsOf: file, encoding: .utf8)
        var text = ""
        var tags: [ShapedLine.Kind] = []
        let lines = ShapeRules.lines(of: content)
        for (line, next) in zip(lines, lines.dropFirst().map(\.range.lowerBound) + [content.endIndex]) {
            let taggedLine = content[line.range]
            if taggedLine.isEmpty {
                tags.append(.blank)
            } else {
                tags.append(try #require(Self.kinds[taggedLine.prefix(2)], "\(name): untagged line \(taggedLine)"))
                text += taggedLine.dropFirst(2)
            }
            text += content[line.range.upperBound..<next]
        }
        let shaped = ShapeRules.lines(of: text)
        try #require(shaped.count == tags.count, "\(name): \(shaped.count) lines shaped")
        tagged = zip(tags, shaped).enumerated().filter { $0.element.0 != .blank }.map { number, pair in
            Line(place: "\(name):\(number + 1)", tag: pair.0, given: pair.1.kind)
        }
    }

    private static let kinds: [Substring: ShapedLine.Kind] = [
        "h ": .written(.heading), "l ": .written(.label), "i ": .written(.listItem), "t ": .written(.text),
    ]
}
