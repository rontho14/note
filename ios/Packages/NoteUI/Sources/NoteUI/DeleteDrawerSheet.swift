import NoteCore
import SwiftUI

struct DeleteDrawerSheet: View {
    let drawer: DrawerSummary
    let onDelete: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Delete \(drawer.name)?")
                .font(Typeface.sheetHeading)
                .foregroundStyle(Palette.ink)
                .lineLimit(1)
                .truncationMode(.middle)
                .padding(.bottom, Layout.headingBottom)
            Palette.hairline.frame(height: 1)
            Text(whereItsNotesGo)
                .textStyle(Typeface.view)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Layout.messageTop)
            Spacer(minLength: Layout.messageTop)
            HStack(spacing: Layout.buttonGap) {
                Button {
                    dismiss()
                } label: {
                    PillLabel(words: "Cancel", look: .outlined)
                }
                .accessibilityIdentifier(AccessibilityID.deletionCancel)
                Button {
                    onDelete()
                    dismiss()
                } label: {
                    PillLabel(words: "Delete", look: .filled)
                }
                .accessibilityIdentifier(AccessibilityID.deletionConfirm)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, ListLayout.side)
        .padding(.top, Layout.top)
        .padding(.bottom, Layout.bottom)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.deletion)
        .presentationDetents([.height(Layout.height)])
        .presentationBackground(Palette.surface)
        .presentationCornerRadius(Layout.corner)
    }

    private var whereItsNotesGo: String {
        switch drawer.savedNoteCount {
        case 0: "It holds no notes."
        case 1: "Its 1 note moves to Unsorted. Nothing is lost."
        case let count: "Its \(count.formatted()) notes move to Unsorted. Nothing is lost."
        }
    }
}

private enum Layout {
    static let height: CGFloat = 264
    static let top: CGFloat = 26
    static let bottom: CGFloat = 8
    static let headingBottom: CGFloat = 12
    static let messageTop: CGFloat = 22
    static let buttonGap: CGFloat = 10
    static let corner: CGFloat = 8
}
