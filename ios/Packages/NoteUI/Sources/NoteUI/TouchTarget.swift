import SwiftUI

extension View {
    func touchTarget(alignment: Alignment = .center) -> some View {
        frame(minWidth: TouchTarget.side, minHeight: TouchTarget.side, alignment: alignment)
            .contentShape(Rectangle())
    }
}

private enum TouchTarget {
    static let side: CGFloat = 44
}
