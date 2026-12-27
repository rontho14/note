import CoreText
import Foundation
import SwiftUI

enum Typeface {
    static let write = TextStyle(font("SourceSerif4-Italic", size: 17.5), lineHeight: 28)
    static let view = TextStyle(font("SourceSerif4-Roman", size: 17.5), lineHeight: 28)
    static let viewHeading = TextStyle(font("BodoniModa-Roman", weight: 500, size: 30), lineHeight: 34)
    static let viewLabel = TextStyle(font("SourceSerif4-Italic", size: 16.5), lineHeight: 26)
    static let unsorted = Font(font("BodoniModa-Italic", size: 28))
    static let drawer = Font(font("BodoniModa-Roman", weight: 500, size: 28))
    static let sheetUnsorted = Font(font("BodoniModa-Italic", size: 22))
    static let sheetDrawer = Font(font("BodoniModa-Roman", weight: 500, size: 22))
    static let numeral = Font(font("SourceSerif4-Italic", size: 14))
    static let sheetHeading = Font(font("BodoniModa-Italic", weight: 500, size: 26))
    static let preview = Font(font("SourceSerif4-Italic", size: 17))
    static let date = Font(font("SourceSerif4-Roman", size: 13))
    static let label = Font(font("SourceSerif4-Roman", weight: 600, size: 10.5))
    static let title = Font(font("SourceSerif4-Roman", weight: 500, size: 17))
    static let titleInADrawer = Font(font("SourceSerif4-Roman", weight: 500, size: 16))
    static let previewInADrawer = Font(font("SourceSerif4-Italic", size: 16))
    static let count = Font(font("SourceSerif4-Roman", size: 14))
    static let titleField = Font(font("BodoniModa-Roman", weight: 500, size: 26))
    static let titlePlaceholder = Font(font("SourceSerif4-Italic", size: 26))
    static let chip = Font(font("SourceSerif4-Roman", size: 16))
    static let unsortedChip = Font(font("SourceSerif4-Italic", size: 16))
    static let saveButton = Font(font("SourceSerif4-Roman", weight: 500, size: 17.5))
    static let cancelButton = Font(font("SourceSerif4-Roman", size: 17.5))

    static let message = Font(font("SourceSerif4-Italic", size: 15.5))

    private static func font(_ file: String, weight: Int = 400, size: CGFloat) -> CTFont {
        guard
            let url = Bundle.module.url(forResource: file, withExtension: "ttf", subdirectory: "Fonts"),
            let face = (CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor])?.first
        else {
            fatalError("Fonts/\(file).ttf is missing from NoteUI's bundle or isn't a font")
        }
        let attributes: [CFString: Any] = [
            kCTFontVariationAttribute: [axis("wght"): weight, axis("opsz"): size],
            kCTFontFeatureSettingsAttribute: [
                [kCTFontOpenTypeFeatureTag: "onum", kCTFontOpenTypeFeatureValue: 1]
            ],
        ]
        return CTFontCreateWithFontDescriptor(
            CTFontDescriptorCreateCopyWithAttributes(face, attributes as CFDictionary), size, nil)
    }

    private static func axis(_ tag: String) -> Int {
        tag.utf8.reduce(0) { $0 << 8 | Int($1) }
    }

}

struct TextStyle {
    let font: Font
    let lineSpacing: CGFloat

    init(_ font: CTFont, lineHeight: CGFloat) {
        self.font = Font(font)
        lineSpacing = lineHeight - (CTFontGetAscent(font) + CTFontGetDescent(font) + CTFontGetLeading(font))
    }
}

extension View {
    func textStyle(_ style: TextStyle) -> some View {
        font(style.font).lineSpacing(style.lineSpacing)
    }
}
