import SwiftUI

struct StripPaging: ScrollTargetBehavior {
    let heldPage: Int
    let leavingTheHeldPage: Leaving
    let onHeldSwipe: () -> Void

    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        let width = context.containerSize.width
        guard width > 0 else {
            return
        }
        let start = (context.originalTarget.rect.minX / width).rounded()
        let landing = (target.rect.minX / width).rounded().clamped(to: start - 1...start + 1)
        if leavingTheHeldPage == .held, start == CGFloat(heldPage), landing < start {
            target.rect.origin.x = start * width
            Task { onHeldSwipe() }
        } else {
            target.rect.origin.x = landing * width
        }
    }
}

extension Comparable {
    fileprivate func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
