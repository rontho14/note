import SwiftUI

extension Path {
    nonisolated func scaledFromTheIconGrid(to rect: CGRect) -> Path {
        let unit = min(rect.width, rect.height) / 24
        return applying(CGAffineTransform(a: unit, b: 0, c: 0, d: unit, tx: rect.minX, ty: rect.minY))
    }
}
