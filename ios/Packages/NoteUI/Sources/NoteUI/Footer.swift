import SwiftUI

struct Footer: View {
    static let height = Layout.top + Layout.icons

    @Binding var current: ScreenStrip.Position?
    let bottomInset: CGFloat
    let onTap: (ScreenStrip.Position) -> Void

    var body: some View {
        GeometryReader { geometry in
            let width = inactiveWidth(within: geometry.size.width)
            ZStack(alignment: .leading) {
                if let index = FooterIcon.allCases.firstIndex(where: { $0.screen == current }) {
                    Capsule()
                        .fill(Palette.accent)
                        .frame(width: width * Layout.activeWidth)
                        .offset(x: CGFloat(index) * (width + Layout.gap))
                }
                HStack(spacing: Layout.gap) {
                    ForEach(FooterIcon.allCases, id: \.self) { icon in
                        button(icon, width: icon.screen == current ? width * Layout.activeWidth : width)
                    }
                }
            }
        }
        .frame(height: Layout.icons)
        .padding(.top, Layout.top)
        .padding(.bottom, bottomInset)
        .padding(.horizontal, Layout.side)
        .background {
            Palette.paper
                .overlay(alignment: .top) { Palette.hairline.frame(height: 1) }
        }
        .animation(.easeOut, value: current)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.footer)
    }

    private func button(_ icon: FooterIcon, width: CGFloat) -> some View {
        Button {
            onTap(icon.screen)
        } label: {
            icon.shape
                .stroke(icon.screen == current ? Palette.surface : Palette.second, style: .icon)
                .frame(width: Layout.icon, height: Layout.icon)
                .frame(width: width, height: Layout.icons)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(icon.name)
        .accessibilityAddTraits(icon.screen == current ? .isSelected : [])
        .accessibilityIdentifier(icon.identifier)
    }

    private func inactiveWidth(within width: CGFloat) -> CGFloat {
        let inactive = CGFloat(FooterIcon.allCases.count - 1)
        return (width - inactive * Layout.gap) / (inactive + Layout.activeWidth)
    }
}

private enum FooterIcon: CaseIterable {
    case drawers, notes, write

    var screen: ScreenStrip.Position {
        switch self {
        case .drawers: .drawers
        case .notes: .notes
        case .write: .write
        }
    }

    var shape: AnyShape {
        switch self {
        case .drawers: AnyShape(DrawersIcon())
        case .notes: AnyShape(NotesIcon())
        case .write: AnyShape(WriteIcon())
        }
    }

    var name: String {
        switch self {
        case .drawers: "Drawers"
        case .notes: "Notes"
        case .write: "Write"
        }
    }

    var identifier: String {
        switch self {
        case .drawers: AccessibilityID.footerDrawers
        case .notes: AccessibilityID.footerNotes
        case .write: AccessibilityID.footerWrite
        }
    }
}

private enum Layout {
    static let top: CGFloat = 8
    static let icons: CGFloat = 48
    static let icon: CGFloat = 24
    static let side: CGFloat = 14
    static let gap: CGFloat = 6
    static let activeWidth: CGFloat = 1.7
}
