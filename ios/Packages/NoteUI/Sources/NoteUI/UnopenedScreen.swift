public import Foundation
public import NoteCore
public import SwiftUI

public struct UnopenedScreen: View {
    private let error: NoteStorageError
    private let files: [URL]
    private let onTryAgain: () -> Void

    public init(error: NoteStorageError, files: [URL], onTryAgain: @escaping () -> Void) {
        self.error = error
        self.files = files
        self.onTryAgain = onTryAgain
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Layout.gap) {
            Text("The notes couldn't be opened. \(error.reason)")
                .accessibilityIdentifier(AccessibilityID.unopenedText)
            Text(advice)
                .foregroundStyle(Palette.second)
            Button(action: onTryAgain) {
                action("Try again")
            }
            .accessibilityIdentifier(AccessibilityID.unopenedRetry)
            if !files.isEmpty {
                ShareLink(items: files) {
                    action("Save a copy of the notes file")
                }
                .accessibilityIdentifier(AccessibilityID.unopenedShare)
            }
        }
        .textStyle(Typeface.view)
        .foregroundStyle(Palette.ink)
        .buttonStyle(.plain)
        .padding(.horizontal, TextMargins.side)
        .padding(.top, TextMargins.firstLineTop)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Palette.paper)
        .ignoresSafeArea(.container, edges: .top)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.unopened)
    }

    private var advice: String {
        switch error {
        case .phoneIsFull: "Nothing was deleted. Free some space, then try again."
        case .emptyNote, .sqlite, .system: "Nothing was deleted."
        }
    }

    private func action(_ words: String) -> some View {
        Text(words)
            .underline()
            .foregroundStyle(Palette.accentText)
            .frame(minHeight: Layout.touch)
            .contentShape(Rectangle())
    }
}

private enum Layout {
    static let gap: CGFloat = 12
    static let touch: CGFloat = 44
}
