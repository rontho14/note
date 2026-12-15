import Testing

@testable import NoteCore

struct TypoToleranceTests {
    @Test(arguments: [
        ("tomorrow", "tomorrow", 0), ("tomorow", "tomorrow", 1), ("tomorrrow", "tomorrow", 1),
        ("tomorrpw", "tomorrow", 1), ("tomorrwo", "tomorrow", 1), ("otmorrow", "tomorrow", 1),
        ("tmorow", "tomorrow", 2), ("", "cat", 3), ("cat", "", 3), ("abc", "ca", 3),
    ])
    func theDistanceCountsAddedRemovedChangedAndSwappedLetters(a: String, b: String, edits: Int) {
        #expect(TypoTolerance.restrictedDamerauDistance(Array(a.unicodeScalars), Array(b.unicodeScalars)) == edits)
    }

    @Test(arguments: [("tree", 1), ("garden", 1), ("bicycle", 1), ("tomorrow", 2), ("replication", 2)])
    func aWordAllowsMoreEditsTheLongerItIs(word: String, edits: Int) {
        #expect(
            TypoTolerance.correction(for: word) == .correctable(TypoTolerance.MisspelledWord(word: word, edits: edits)))
    }

    @Test(arguments: ["cst", "at", "a"])
    func aWordOfThreeLettersOrFewerIsNeverCorrected(word: String) {
        #expect(TypoTolerance.correction(for: word) == .noCorrection)
    }

    @Test func aCloseWordIsWithinTheEditsTheWordAllows() throws {
        #expect(
            try closeWords(to: "form", among: ["from", "foam", "farm", "forum", "frame"]) == [
                "farm", "foam", "forum", "from",
            ])
        #expect(try misspelled("tmorow").closeWords(among: ["tomorrow"]) == .noCloseWord)
        #expect(try closeWords(to: "tmorrow", among: ["tomorrow"]) == ["tomorrow"])
    }

    @Test func theClosestComeFirstAndTheWordItselfIsLeftOut() throws {
        #expect(
            try closeWords(to: "consensus", among: ["consensus", "consensuses", "consensual"]) == [
                "consensual", "consensuses",
            ])
        #expect(
            try closeWords(to: "replicaton", among: ["replications", "duplication", "replication"]) == [
                "replication", "replications",
            ])
    }

    @Test func aWordBecomesAtMostTheLimitOfCloseWords() throws {
        let candidates = (0..<(TypoTolerance.closeWordLimit + 5)).map { "rest\(Character(UnicodeScalar(97 + $0)!))" }

        #expect(try closeWords(to: "restx", among: candidates).count == TypoTolerance.closeWordLimit)
    }

    @Test(arguments: [("garden", 5...7), ("tomorrow", 6...10)])
    func aCloseWordIsAtMostTheAllowedEditsLongerOrShorter(word: String, lengths: ClosedRange<Int>) throws {
        #expect(try misspelled(word).closeLengths == lengths)
    }

    @Test func aCombiningMarkCountsAsALetterOfItsOwnAsTheWordListCountsIt() throws {
        let decomposed = "cafe\u{301}s"

        #expect(try misspelled(decomposed).closeLengths == 5...7)
        #expect(try closeWords(to: decomposed, among: ["cafes", "caf\u{E9}s"]) == ["cafes"])
    }

    private func closeWords(to word: String, among candidates: [String]) throws -> [String] {
        guard case .found(let words) = try misspelled(word).closeWords(among: candidates) else {
            throw NoCloseWords(word: word)
        }
        return words.words
    }

    private func misspelled(_ word: String) throws -> TypoTolerance.MisspelledWord {
        guard case .correctable(let misspelled) = TypoTolerance.correction(for: word) else {
            throw NotCorrectable(word: word)
        }
        return misspelled
    }

    private struct NotCorrectable: Error {
        let word: String
    }

    private struct NoCloseWords: Error {
        let word: String
    }
}
