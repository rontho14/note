import NoteCore
import SwiftUI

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

enum NoteLinesLayout {
    static let main: CGFloat = 24
    static let under: CGFloat = 15
    static let height = main + under
}

extension NoteLines where Main == NoteMainLine, Under == NoteLabel {
    init(summary: NoteSummary) {
        self.init {
            NoteMainLine(summary: summary)
        } under: {
            NoteLabel(kind: summary.kind)
        }
    }
}

struct NoteMainLine: View {
    let summary: NoteSummary
    var type = NoteLineType.inAList

    var body: some View {
        HStack(spacing: Layout.ringGap) {
            if summary.kind == .draft {
                Circle()
                    .stroke(Palette.accent, lineWidth: Layout.ringStroke)
                    .frame(width: Layout.ring, height: Layout.ring)
            }
            if let title = summary.title {
                Text(title)
                    .font(type.title)
                    .foregroundStyle(Palette.ink)
            } else {
                Text(summary.preview)
                    .font(type.preview)
                    .foregroundStyle(Palette.second)
            }
        }
    }
}

enum NoteLineType {
    case inAList
    case inADrawer

    fileprivate var title: Font {
        switch self {
        case .inAList: Typeface.title
        case .inADrawer: Typeface.titleInADrawer
        }
    }

    fileprivate var preview: Font {
        switch self {
        case .inAList: Typeface.preview
        case .inADrawer: Typeface.previewInADrawer
        }
    }
}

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
        case .saved(in: .unsorted): "UNSORTED"
        case .saved(in: .named(let drawer)): drawer.localizedUppercase
        }
    }
}

extension NoteSummary {
    var titleOrPreview: String {
        title ?? preview
    }
}

private enum Layout {
    static let ring: CGFloat = 7
    static let ringStroke: CGFloat = 1.4
    static let ringGap: CGFloat = 8
    static let labelTracking: CGFloat = 1.05
}
