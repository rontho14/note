import SwiftUI

nonisolated struct CheckIcon: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addLines([CGPoint(x: 5, y: 12.5), CGPoint(x: 9.5, y: 17), CGPoint(x: 19, y: 7.5)])
        return path.scaledFromTheIconGrid(to: rect)
    }
}
