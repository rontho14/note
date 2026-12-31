import SwiftUI

nonisolated struct DrawersIcon: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addRoundedRect(
            in: CGRect(x: 4, y: 4, width: 16, height: 16), cornerSize: CGSize(width: 1.5, height: 1.5))
        path.addLines([CGPoint(x: 4, y: 12), CGPoint(x: 20, y: 12)])
        path.addLines([CGPoint(x: 10, y: 8), CGPoint(x: 14, y: 8)])
        path.addLines([CGPoint(x: 10, y: 16), CGPoint(x: 14, y: 16)])
        return path.scaledFromTheIconGrid(to: rect)
    }
}
