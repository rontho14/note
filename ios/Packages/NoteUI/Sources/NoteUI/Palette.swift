import SwiftUI

enum Palette {
    static let paper = Color(red: 0xF8 / 255, green: 0xF4 / 255, blue: 0xEC / 255)
    static let ink = Color(red: 0x1A / 255, green: 0x1C / 255, blue: 0x12 / 255)
    static let scrim = ink.opacity(0.36)
    static let hairline = Color(red: 0xE2 / 255, green: 0xDC / 255, blue: 0xCD / 255)
    static let second = Color(red: 0x6B / 255, green: 0x5E / 255, blue: 0x53 / 255)
    static let surface = Color(red: 0xFF / 255, green: 0xFD / 255, blue: 0xF8 / 255)
    static let accent = Color(red: 0x66 / 255, green: 0x02 / 255, blue: 0x3C / 255)
    static let accentText = accent
    static let justSaved = accent.opacity(0.07)
    static let match = accent.opacity(0.14)
}
