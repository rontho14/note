import SwiftUI

nonisolated struct WriteIcon: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addLines([CGPoint(x: 4, y: 20), CGPoint(x: 5, y: 16), CGPoint(x: 16.5, y: 4.5)])
        path.addQuadCurve(to: CGPoint(x: 19, y: 4.5), control: CGPoint(x: 17.75, y: 3.5))
        path.addLine(to: CGPoint(x: 19.5, y: 5))
        path.addQuadCurve(to: CGPoint(x: 19.5, y: 7.5), control: CGPoint(x: 20.5, y: 6.25))
        path.addLine(to: CGPoint(x: 8, y: 19))
        path.closeSubpath()
        return path.scaledFromTheIconGrid(to: rect)
    }
}
