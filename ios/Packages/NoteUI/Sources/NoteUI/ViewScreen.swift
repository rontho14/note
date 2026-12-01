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
        .textColor(Palette.ink)
        .textRenderer(DetectedUnderline(color: Palette.second))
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
                    heading(Text(title))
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
        case .line(let line):
            self.line(words(of: line, in: text), kind: line.kind)
        case .gap:
            Spacer().frame(height: Layout.paragraphGap)
        }
    }

    @ViewBuilder private func line(_ words: Text, kind: WrittenKind) -> some View {
        switch kind {
        case .heading:
            heading(words)
                .accessibilityIdentifier(AccessibilityID.viewHeading)
        case .label:
            words
                .textStyle(Typeface.viewLabel)
                .textColor(Palette.second)
                .accessibilityIdentifier(AccessibilityID.viewLabel)
        case .listItem:
            HStack(alignment: .firstTextBaseline, spacing: Layout.diamondGap) {
                Diamond()
                    .fill(Palette.second)
                    .frame(width: Layout.diamondSize, height: Layout.diamondSize)
                    .alignmentGuide(.firstTextBaseline) { $0.height / 2 + Layout.diamondAboveBaseline }
                    .accessibilityHidden(true)
                words
                    .textStyle(Typeface.view)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier(AccessibilityID.viewItem)
        case .text:
            words
                .textStyle(Typeface.view)
                .accessibilityIdentifier(AccessibilityID.viewText)
        }
    }

    /// The line's words, each detected item a link that `DetectedUnderline` underlines.
    private func words(of line: Page.Line, in text: String) -> Text {
        line.parts.map { part in
            switch part {
            case .words(let words):
                Text(text[words])
            case .item(let range, let url):
                Text(AttributedString(text[range], attributes: AttributeContainer().link(url)))
                    .customAttribute(DetectedItemRun())
            }
        }
        .reduce(Text(verbatim: "")) { Text("\($0)\($1)") }
    }

    private func heading(_ words: Text) -> some View {
        words
            .textStyle(Typeface.viewHeading)
            .tracking(Layout.headingTracking)
            .padding(.bottom, Layout.headingGap)
            .accessibilityAddTraits(.isHeader)
    }
}

extension View {
    /// Sets the text's color and its links' tint together, so a detected item keeps the color of the text around it.
    fileprivate func textColor(_ color: Color) -> some View {
        foregroundStyle(color).tint(color)
    }
}

/// Marks a run of text as a detected item: a link, phone number, address or date.
nonisolated private struct DetectedItemRun: TextAttribute {}

/// Draws text, with DESIGN.md's underline under each detected item, `Layout.underlineBelowBaseline` below the
/// baseline. The system's underline can't be moved off the baseline, so the line is drawn here. `color` is passed in
/// because `Palette` belongs to the main actor and drawing doesn't.
nonisolated private struct DetectedUnderline: TextRenderer {
    let color: Color

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        for line in layout {
            for run in line {
                context.draw(run)
                if case .some = run[DetectedItemRun.self] {
                    let bounds = run.typographicBounds
                    let underline = CGRect(
                        x: bounds.rect.minX, y: bounds.origin.y + Layout.underlineBelowBaseline,
                        width: bounds.rect.width, height: Layout.underlineThickness)
                    context.fill(Path(underline), with: .color(color))
                }
            }
        }
    }
}

/// DESIGN.md's View numbers, beside the margins it shares with write.
nonisolated private enum Layout {
    /// Below a heading, whether a blank line or the next line follows it.
    static let headingGap: CGFloat = 18
    /// Where blank lines part two lines, unless the upper one is a heading.
    static let paragraphGap: CGFloat = 26
    /// How far below the baseline a detected item's underline runs, and how thick it is.
    static let underlineBelowBaseline: CGFloat = 4
    static let underlineThickness: CGFloat = 1
    /// Bodoni Moda's tracking on view headings, -1% of its 30 points.
    static let headingTracking: CGFloat = -0.3
    static let diamondSize: CGFloat = 5
    /// From the diamond to the item's text.
    static let diamondGap: CGFloat = 14
    /// How far the diamond's middle sits above the baseline, near the middle of a lowercase letter.
    static let diamondAboveBaseline: CGFloat = 4.5
}
