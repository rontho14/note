import SwiftUI

nonisolated struct TrashIcon: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addLines([CGPoint(x: 4, y: 7), CGPoint(x: 20, y: 7)])
        path.addLines([
            CGPoint(x: 9.5, y: 7), CGPoint(x: 9.5, y: 4.5), CGPoint(x: 14.5, y: 4.5), CGPoint(x: 14.5, y: 7),
        ])
        path.addLines([CGPoint(x: 6, y: 7), CGPoint(x: 7, y: 20), CGPoint(x: 17, y: 20), CGPoint(x: 18, y: 7)])
        path.addLines([CGPoint(x: 10.5, y: 10.5), CGPoint(x: 10.5, y: 16.5)])
        path.addLines([CGPoint(x: 13.5, y: 10.5), CGPoint(x: 13.5, y: 16.5)])
        return path.scaledFromTheIconGrid(to: rect)
    }
}
