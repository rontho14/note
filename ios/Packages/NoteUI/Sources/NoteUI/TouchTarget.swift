import SwiftUI

extension View {
    func touchTarget(alignment: Alignment = .center) -> some View {
        frame(minWidth: TouchTarget.side, minHeight: TouchTarget.side, alignment: alignment)
            .contentShape(Rectangle())
    }
}

private enum TouchTarget {
    static let smallestOnScreen: CGFloat = 44
    static let lostWhenASheetShrinks: CGFloat = 4
    static let side = smallestOnScreen + lostWhenASheetShrinks
}
