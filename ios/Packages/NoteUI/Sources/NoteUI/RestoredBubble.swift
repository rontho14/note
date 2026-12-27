import NoteCore
import SwiftUI

struct RestoredBubble: View {
    let kind: NoteSummary.Kind

    var body: some View {
        VStack(alignment: .trailing, spacing: 0) {
            Text(words)
                .lineLimit(1)
                .font(Typeface.message)
                .foregroundStyle(Palette.surface)
                .padding(.horizontal, Layout.side)
                .padding(.vertical, Layout.top)
                .background(RoundedRectangle(cornerRadius: Layout.corner).fill(Palette.ink))
            DownPointer()
                .fill(Palette.ink)
                .frame(width: Layout.pointer, height: Layout.pointer / 2)
                .padding(.trailing, Layout.pointerInset)
        }
        .transition(.opacity)
    }

    private var words: String {
        switch kind {
        case .draft: "Back as a draft"
        case .saved(in: .unsorted): "Back in Unsorted"
        case .saved(in: .named(let drawer)): "Back in \(drawer)"
        }
    }
}

private struct DownPointer: Shape {
    nonisolated func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

private enum Layout {
    static let side: CGFloat = 14
    static let top: CGFloat = 8
    static let corner: CGFloat = 8
    static let pointer: CGFloat = 12
    static let pointerInset: CGFloat = 20
}
