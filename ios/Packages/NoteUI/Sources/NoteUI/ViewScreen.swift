import NoteCore
import SwiftUI

/// The note on write set as a page: the same text in roman, its title above it, and each line drawn as the kind its
/// shape gives it. Nothing here can be typed into or selected.
struct ViewScreen: View {
    let model: WriteModel

    var body: some View {
        ScrollView(.vertical) {
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, TextMargins.side)
                .padding(.top, TextMargins.firstLineTop)
                .padding(.bottom, TextMargins.side)
        }
        .ignoresSafeArea(.container, edges: .top)
        .scrollIndicators(.hidden)
        .foregroundStyle(Palette.ink)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.view)
    }

    @ViewBuilder private var content: some View {
        switch model.page {
        case .blank:
            blank
        case .plain(let text):
            Text(text)
                .textStyle(Typeface.view)
        case .built(let page):
            LazyVStack(alignment: .leading, spacing: 0) {
                if let title = page.title {
                    heading(title)
                        .accessibilityIdentifier(AccessibilityID.viewTitle)
                }
                ForEach(Array(page.rows.enumerated()), id: \.offset) { _, row in
                    self.row(row, of: page.text)
                }
            }
        }
    }

    /// Blank paper that VoiceOver can still land on, so its scroll back to write has somewhere to start.
    private var blank: some View {
        Color.clear
            .frame(height: TextMargins.firstLineTop)
            .accessibilityElement()
            .accessibilityLabel("Blank note")
            .accessibilityIdentifier(AccessibilityID.viewBlank)
    }

    @ViewBuilder private func row(_ row: Page.Row, of text: String) -> some View {
        switch row {
        case .line(let kind, let line):
            self.line(text[line], kind: kind)
        case .gap:
            Spacer().frame(height: Layout.paragraphGap)
        }
    }

    @ViewBuilder private func line(_ text: Substring, kind: WrittenKind) -> some View {
        switch kind {
        case .heading:
            heading(String(text))
                .accessibilityIdentifier(AccessibilityID.viewHeading)
        case .label:
            Text(text)
                .textStyle(Typeface.viewLabel)
                .foregroundStyle(Palette.second)
                .accessibilityIdentifier(AccessibilityID.viewLabel)
        case .listItem:
            HStack(alignment: .firstTextBaseline, spacing: Layout.diamondGap) {
                Diamond()
                    .fill(Palette.second)
                    .frame(width: Layout.diamondSize, height: Layout.diamondSize)
                    .alignmentGuide(.firstTextBaseline) { $0.height / 2 + Layout.diamondAboveBaseline }
                    .accessibilityHidden(true)
                Text(text)
                    .textStyle(Typeface.view)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier(AccessibilityID.viewItem)
        case .text:
            Text(text)
                .textStyle(Typeface.view)
                .accessibilityIdentifier(AccessibilityID.viewText)
        }
    }

    private func heading(_ text: String) -> some View {
        Text(text)
            .textStyle(Typeface.viewHeading)
            .tracking(Layout.headingTracking)
            .padding(.bottom, Layout.headingGap)
            .accessibilityAddTraits(.isHeader)
    }
}

/// DESIGN.md's View numbers, beside the margins it shares with write.
nonisolated private enum Layout {
    /// Below a heading, whether a blank line or the next line follows it.
    static let headingGap: CGFloat = 18
    /// Where blank lines part two lines, unless the upper one is a heading.
    static let paragraphGap: CGFloat = 26
    /// Bodoni Moda's tracking on view headings, -1% of its 30 points.
    static let headingTracking: CGFloat = -0.3
    static let diamondSize: CGFloat = 5
    /// From the diamond to the item's text.
    static let diamondGap: CGFloat = 14
    /// How far the diamond's middle sits above the baseline, near the middle of a lowercase letter.
    static let diamondAboveBaseline: CGFloat = 4.5
}
