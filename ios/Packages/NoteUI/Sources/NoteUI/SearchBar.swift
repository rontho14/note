import SwiftUI

/// The notes screen's search field: a rounded bar holding a magnifier, with its border in ink while it has focus. It has
/// no placeholder word, no clear button and no cancel button: deleting the text brings the list back.
struct SearchBar: View {
    @Binding var typed: String
    @FocusState.Binding var focused: Bool

    var body: some View {
        HStack(spacing: Layout.iconGap) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Palette.second)
                .accessibilityHidden(true)
            TextField("", text: $typed)
                .font(Typeface.title)
                .foregroundStyle(Palette.ink)
                .tint(Palette.accent)
                .focused($focused)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.search)
                .accessibilityLabel("Search")
                .accessibilityAddTraits(.isSearchField)
                .accessibilityIdentifier(AccessibilityID.notesSearch)
        }
        .padding(.horizontal, Layout.side)
        .frame(height: Layout.height)
        .background(Capsule().fill(Palette.surface))
        .overlay(Capsule().strokeBorder(focused ? Palette.ink : Palette.hairline, lineWidth: Layout.border))
        .contentShape(Capsule())
        .onTapGesture { focused = true }
    }
}

/// DESIGN.md's search bar numbers.
private enum Layout {
    static let height: CGFloat = 44
    static let side: CGFloat = 16
    static let iconGap: CGFloat = 10
    static let border: CGFloat = 1
}
