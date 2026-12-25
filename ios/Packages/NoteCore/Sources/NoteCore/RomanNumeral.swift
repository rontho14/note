public enum RomanNumeral {
    private static let symbols: [(value: Int, letters: String)] = [
        (1_000, "m"), (900, "cm"), (500, "d"), (400, "cd"), (100, "c"), (90, "xc"), (50, "l"),
        (40, "xl"), (10, "x"), (9, "ix"), (5, "v"), (4, "iv"), (1, "i"),
    ]

    public static func text(for number: Int) -> String {
        var left = number
        var text = ""
        for symbol in symbols {
            text += String(repeating: symbol.letters, count: left / symbol.value)
            left %= symbol.value
        }
        return text
    }
}
