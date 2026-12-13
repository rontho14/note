import Foundation
import NoteCore
import SwiftUI

/// A search result, laid out as a notes row: its date, then the line that matched in roman with each match tinted, and
/// under it the note's drawer label and its title, unless the line is the title.
struct SearchResultRow: View {
    let result: SearchResult
    let now: Date

    var body: some View {
        DatedRow(date: result.modifiedAt, now: now, lines: lines)
    }

    /// The matched line, over the note's drawer label and its title when the line isn't the title.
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

    /// The matched line with `Palette.match` behind each match, or the untinted first line as it is.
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
    /// What VoiceOver reads for the result: its line, then its title, so the match is heard as well as seen.
    var spoken: String {
        switch line.under {
        case .title(let title): "\(line.shown), \(title)"
        case .nothing: line.shown
        }
    }
}

/// DESIGN.md's numbers for the line under a result.
private enum Layout {
    static let titleGap: CGFloat = 8
}
