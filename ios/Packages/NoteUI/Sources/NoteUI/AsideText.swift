import SwiftUI

/// Words about a list rather than a note in it, such as that nothing matches or how long the trash keeps notes: in
/// italic, in the second color.
struct AsideText: View {
    let words: String

    init(_ words: String) {
        self.words = words
    }

    var body: some View {
        Text(words)
            .font(Typeface.preview)
            .foregroundStyle(Palette.second)
    }
}
