import SwiftUI

nonisolated struct NotesIcon: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addLines([CGPoint(x: 5, y: 7), CGPoint(x: 19, y: 7)])
        path.addLines([CGPoint(x: 5, y: 12), CGPoint(x: 19, y: 12)])
        path.addLines([CGPoint(x: 5, y: 17), CGPoint(x: 14, y: 17)])
        return path.scaledFromTheIconGrid(to: rect)
    }
}
