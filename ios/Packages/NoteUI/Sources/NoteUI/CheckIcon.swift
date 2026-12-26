import SwiftUI

nonisolated struct CheckIcon: Shape {
    func path(in rect: CGRect) -> Path {
        let unit = min(rect.width, rect.height) / 24
        var path = Path()
        path.addLines(
            [CGPoint(x: 5, y: 12.5), CGPoint(x: 9.5, y: 17), CGPoint(x: 19, y: 7.5)].map {
                CGPoint(x: rect.minX + $0.x * unit, y: rect.minY + $0.y * unit)
            })
        return path
    }
}
