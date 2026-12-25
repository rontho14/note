import NoteCore
import Testing

struct RomanNumeralTests {
    @Test(arguments: [
        (1, "i"), (3, "iii"), (4, "iv"), (8, "viii"), (9, "ix"), (14, "xiv"), (40, "xl"), (49, "xlix"), (90, "xc"),
        (400, "cd"), (1_994, "mcmxciv"),
    ])
    func aNumberReadsAsItsLowercaseNumeral(number: Int, numeral: String) {
        #expect(RomanNumeral.text(for: number) == numeral)
    }
}
