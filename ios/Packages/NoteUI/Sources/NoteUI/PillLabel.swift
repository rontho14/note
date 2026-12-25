import SwiftUI

struct PillLabel: View {
    enum Look {
        case filled
        case outlined
    }

    let words: String
    let look: Look

    var body: some View {
        switch look {
        case .filled:
            shaped(Text(words).font(Typeface.saveButton).foregroundStyle(Palette.surface))
                .background(Capsule().fill(Palette.accent))
        case .outlined:
            shaped(Text(words).font(Typeface.cancelButton).foregroundStyle(Palette.ink))
                .overlay { Capsule().strokeBorder(Palette.second, lineWidth: 1) }
        }
    }

    private func shaped(_ text: Text) -> some View {
        text
            .frame(maxWidth: .infinity, minHeight: Self.height)
            .contentShape(Capsule())
    }

    static let height: CGFloat = 52
}
