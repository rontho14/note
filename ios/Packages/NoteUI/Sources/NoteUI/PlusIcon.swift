import SwiftUI

nonisolated struct PlusIcon: Shape {
    func path(in rect: CGRect) -> Path {
        let arm = min(rect.width, rect.height) * 7 / 24
        var path = Path()
        path.addLines([CGPoint(x: rect.midX, y: rect.midY - arm), CGPoint(x: rect.midX, y: rect.midY + arm)])
        path.addLines([CGPoint(x: rect.midX - arm, y: rect.midY), CGPoint(x: rect.midX + arm, y: rect.midY)])
        return path
    }
}
