import NoteCore
import SwiftUI

struct ViewScreen: View {
    let model: WriteModel
    let place: StripPlace
    @State private var position = ScrollPosition(idType: Int.self)
    @State private var rowTops = RowTops()
    @State private var visibleContent = CGRect.zero

    var body: some View {
        ScrollView(.vertical) {
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, TextMargins.side)
                .padding(.top, TextMargins.firstLineTop)
                .padding(.bottom, TextMargins.side)
                .coordinateSpace(.named(Self.contentSpace))
        }
        .scrollPosition($position)
        .onScrollGeometryChange(for: CGRect.self, of: \.visibleRect) { visibleContent = $1 }
        .onChange(of: place) { left, now in
            if now == .resting {
                showCaretRow()
            } else if left == .resting {
                model.returnFromView(showing: shownRows)
            }
        }
        .onChange(of: model.viewRowAtCaret) {
            if place == .resting {
                showCaretRow()
            }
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
        case .built(let page, let edition):
            LazyVStack(alignment: .leading, spacing: 0) {
                if let title = page.title {
                    heading(Text(title))
                        .accessibilityIdentifier(AccessibilityID.viewTitle)
                }
                ForEach(Array(page.rows.enumerated()), id: \.offset) { index, row in
                    self.row(row, of: page.text)
                        .id(index)
                        .onGeometryChange(for: CGFloat.self) {
                            $0.frame(in: .named(Self.contentSpace)).minY
                        } action: {
                            rowTops.set($0, ofRow: index, in: edition)
                        }
                }
            }
            .scrollTargetLayout()
        }
    }

    private var shownRows: Range<Int> {
        guard case .built(_, let edition) = model.page else {
            return 0..<0
        }
        return rowTops.rows(of: edition, toppedIn: visibleContent)
    }

    nonisolated private static let contentSpace = "content"

    private func showCaretRow() {
        let row = model.viewRowAtCaret
        if row == 0 {
            position.scrollTo(edge: .top)
        } else {
            position.scrollTo(id: row, anchor: .top)
        }
    }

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
    fileprivate func textColor(_ color: Color) -> some View {
        foregroundStyle(color).tint(color)
    }
}

private struct RowTops {
    private var measured = MeasuredPage.nothing
    private var tops: [Int: CGFloat] = [:]

    mutating func set(_ top: CGFloat, ofRow row: Int, in edition: PageEdition) {
        if measured != .edition(edition) {
            measured = .edition(edition)
            tops = [:]
        }
        tops[row] = top
    }

    func rows(of edition: PageEdition, toppedIn visible: CGRect) -> Range<Int> {
        let shown = tops.filter { visible.minY <= $0.value && $0.value < visible.maxY }.keys
        guard measured == .edition(edition), let first = shown.min(), let last = shown.max() else {
            return 0..<0
        }
        return first..<(last + 1)
    }

    private enum MeasuredPage: Equatable {
        case nothing
        case edition(PageEdition)
    }
}

nonisolated private struct DetectedItemRun: TextAttribute {}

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

nonisolated private enum Layout {
    static let headingGap: CGFloat = 18
    static let paragraphGap: CGFloat = 26
    static let underlineBelowBaseline: CGFloat = 4
    static let underlineThickness: CGFloat = 1
    static let headingTracking: CGFloat = -0.3
    static let diamondSize: CGFloat = 5
    static let diamondGap: CGFloat = 14
    static let diamondAboveBaseline: CGFloat = 4.5
}
