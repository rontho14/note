import NoteCore
import SwiftUI

struct MoveSheet: View {
    let drawers: StoreRead<DrawerList>
    let current: NoteDrawer
    let onMove: (NoteDrawer) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Move to")
                .font(Typeface.sheetHeading)
                .foregroundStyle(Palette.ink)
                .frame(height: Layout.heading)
                .padding(.bottom, Layout.headingBottom)
                .accessibilityAddTraits(.isHeader)
            Palette.hairline.frame(height: 1)
            ScrollView(.vertical) {
                LazyVStack(spacing: 0) {
                    row(.unsorted, place: .unsorted) {
                        Text("Unsorted")
                            .font(Typeface.sheetUnsorted)
                            .foregroundStyle(Palette.second)
                    }
                    ForEach(Array(numbered.enumerated()), id: \.element.id) { index, drawer in
                        row(.drawer(drawer.id), place: .numbered(index + 1)) {
                            Text(drawer.name)
                                .font(Typeface.sheetDrawer)
                                .foregroundStyle(Palette.ink)
                                .lineLimit(1)
                        }
                    }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .padding(.horizontal, ListLayout.side)
        .padding(.top, Layout.top)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.move)
        .presentationDetents([.height(height)])
        .presentationBackground(Palette.surface)
        .presentationCornerRadius(Layout.corner)
    }

    private var numbered: [DrawerSummary] {
        if case .read(let list) = drawers { list.drawers } else { [] }
    }

    private var height: CGFloat {
        Layout.top + Layout.heading + Layout.headingBottom + 1 + Layout.row * CGFloat(numbered.count + 1)
            + Layout.bottom
    }

    private func row(_ drawer: NoteDrawer, place: DrawerPlace, @ViewBuilder name: () -> some View) -> some View {
        Button {
            onMove(drawer)
        } label: {
            DrawerRow(place: place, underline: .hairline, height: .inASheet) {
                name()
                    .padding(.trailing, Layout.checkGap + Layout.check)
            }
            .overlay(alignment: .trailing) {
                if drawer == current {
                    CheckIcon()
                        .stroke(Palette.accentText, style: .icon)
                        .frame(width: Layout.check, height: Layout.check)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(drawer == current ? .isSelected : [])
        .accessibilityIdentifier(AccessibilityID.moveDrawer(drawer))
    }
}

private enum Layout {
    static let top: CGFloat = 26
    static let heading: CGFloat = 34
    static let headingBottom: CGFloat = 12
    static let row: CGFloat = 48
    static let bottom: CGFloat = 8
    static let corner: CGFloat = 8
    static let check: CGFloat = 24
    static let checkGap: CGFloat = 12
}
