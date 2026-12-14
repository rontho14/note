import Foundation
import NoteCore
import SwiftUI

struct SearchResultRow: View {
    let result: SearchResult
    let now: Date

    var body: some View {
        DatedRow(date: result.modifiedAt, now: now, lines: lines)
    }

    private var lines: NoteLines<some View, some View> {
        NoteLines {
            Text(tintedLine)
                .font(Typeface.title)
                .foregroundStyle(Palette.ink)
        } under: {
            HStack(spacing: Layout.titleGap) {
                NoteLabel(kind: result.kind)
                if case .title(let title) = result.line.under {
                    Text(title)
                        .font(Typeface.date)
                        .foregroundStyle(Palette.second)
                }
            }
        }
    }

    private var tintedLine: AttributedString {
        let shown = result.line.shown
        switch result.line.place {
        case .matched(let tinted):
            var line = AttributedString()
            var index = shown.startIndex
            for match in tinted {
                line += AttributedString(shown[index..<match.lowerBound])
                line += AttributedString(shown[match], attributes: AttributeContainer().backgroundColor(Palette.match))
                index = match.upperBound
            }
            return line + AttributedString(shown[index...])
        case .firstLine:
            return AttributedString(shown)
        }
    }
}

extension SearchResult {
    var spoken: String {
        switch line.under {
        case .title(let title): "\(line.shown), \(title)"
        case .nothing: line.shown
        }
    }
}

private enum Layout {
    static let titleGap: CGFloat = 8
}
