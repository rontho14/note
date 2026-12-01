import CoreGraphics

/// Where the text sits on write and on view, which DESIGN.md gives once for both screens.
nonisolated enum TextMargins {
    /// From the screen's edge to the text.
    static let side: CGFloat = 30
    /// From the screen's top to the first line.
    static let firstLineTop: CGFloat = 76
}
