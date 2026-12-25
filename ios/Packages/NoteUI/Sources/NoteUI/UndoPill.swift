import SwiftUI

struct UndoPill: View {
    let onUndo: () -> Void
    let onReadStart: () -> Void
    let onReadEnd: () -> Void
    @AccessibilityFocusState private var isFocused: Bool

    var body: some View {
        HStack {
            Text("In the trash")
            Spacer(minLength: Layout.gap)
            Button(action: onUndo) {
                Text("Undo")
                    .underline()
                    .touchTarget(alignment: .trailing)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(AccessibilityID.notesUndo)
        }
        .font(Typeface.message)
        .foregroundStyle(Palette.surface)
        .padding(.horizontal, Layout.side)
        .frame(height: Layout.height)
        .background(Capsule().fill(Palette.ink))
        .padding(.horizontal, ListLayout.side)
        .padding(.bottom, Layout.bottom)
        .transition(.opacity)
        .accessibilityElement(children: .contain)
        .accessibilityFocused($isFocused)
        .onChange(of: isFocused) { _, focused in
            if focused {
                onReadStart()
            } else {
                onReadEnd()
            }
        }
        .onAppear { AccessibilityNotification.Announcement("In the trash").post() }
    }
}

private enum Layout {
    static let height: CGFloat = 52
    static let side: CGFloat = 22
    static let gap: CGFloat = 12
    static let bottom: CGFloat = 16
}
