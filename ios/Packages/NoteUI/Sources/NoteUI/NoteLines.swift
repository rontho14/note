import NoteCore
import SwiftUI

/// A note as every list draws it: `main` on one line, and `under` on a smaller line beneath it, each cut at the end
/// when it runs too long.
struct NoteLines<Main: View, Under: View>: View {
    @ViewBuilder let main: Main
    @ViewBuilder let under: Under

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            main
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(height: NoteLinesLayout.main)
            under
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(height: NoteLinesLayout.under)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// DESIGN.md's Notes heights for `NoteLines`: the main line, which a row's other columns align with, the line under it,
/// and both.
enum NoteLinesLayout {
    static let main: CGFloat = 24
    static let under: CGFloat = 15
    static let height = main + under
}

extension NoteLines where Main == NoteMainLine, Under == NoteLabel {
    /// The note `summary` as the notes list and the trash draw it: its main line over its drawer label.
    init(summary: NoteSummary) {
        self.init {
            NoteMainLine(summary: summary)
        } under: {
            NoteLabel(kind: summary.kind)
        }
    }
}

/// A note's main line as `NoteLines(summary:)` draws it: its title in roman ink, or its first words in italic in the
/// second color when it has none, after an accent ring for a draft.
struct NoteMainLine: View {
    let summary: NoteSummary

    var body: some View {
        HStack(spacing: Layout.ringGap) {
            if summary.kind == .draft {
                Circle()
                    .stroke(Palette.accent, lineWidth: Layout.ringStroke)
                    .frame(width: Layout.ring, height: Layout.ring)
            }
            if let title = summary.title {
                Text(title)
                    .font(Typeface.title)
                    .foregroundStyle(Palette.ink)
            } else {
                Text(summary.preview)
                    .font(Typeface.preview)
                    .foregroundStyle(Palette.second)
            }
        }
    }
}

/// The drawer label under a note in a list: `DRAFT` for a draft, `UNSORTED` for a saved note.
struct NoteLabel: View {
    let kind: NoteSummary.Kind

    var body: some View {
        Text(text)
            .font(Typeface.label)
            .tracking(Layout.labelTracking)
            .foregroundStyle(Palette.second)
    }

    private var text: String {
        switch kind {
        case .draft: "DRAFT"
        case .saved: "UNSORTED"
        }
    }
}

extension NoteSummary {
    /// What a note's main line reads, as `NoteMainLine` draws it: its title, or its first words when it has none.
    var titleOrPreview: String {
        title ?? preview
    }
}

/// DESIGN.md's Notes numbers for a note's line and label.
private enum Layout {
    static let ring: CGFloat = 7
    static let ringStroke: CGFloat = 1.4
    static let ringGap: CGFloat = 8
    /// 10% of the label's 10.5 points.
    static let labelTracking: CGFloat = 1.05
}
