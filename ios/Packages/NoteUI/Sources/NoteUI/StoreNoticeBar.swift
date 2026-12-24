import SwiftUI

extension View {
    func storeNotice(_ notice: Showing<StoreNotice>, onTryAgain: @escaping () -> Void) -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) {
            if case .shown(let notice) = notice {
                StoreNoticeBar(text: notice.text, onTryAgain: onTryAgain)
            }
        }
    }
}

private struct StoreNoticeBar: View {
    let text: String
    let onTryAgain: () -> Void

    var body: some View {
        HStack(spacing: Layout.gap) {
            Text(text)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier(AccessibilityID.noticeText)
            Button(action: onTryAgain) {
                Text("Try again")
                    .underline()
                    .frame(minHeight: Layout.height)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(AccessibilityID.noticeRetry)
        }
        .font(Typeface.message)
        .foregroundStyle(Palette.surface)
        .padding(.horizontal, Layout.side)
        .background(RoundedRectangle(cornerRadius: Layout.height / 2).fill(Palette.ink))
        .padding(.horizontal, ListLayout.side)
        .padding(.vertical, Layout.around)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.notice)
        .onChange(of: text, initial: true) { _, text in
            AccessibilityNotification.Announcement(text).post()
        }
    }
}

private enum Layout {
    static let height: CGFloat = 52
    static let side: CGFloat = 22
    static let gap: CGFloat = 12
    static let around: CGFloat = 8
}
