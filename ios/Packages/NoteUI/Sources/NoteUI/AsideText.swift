import SwiftUI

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
