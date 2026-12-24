import SwiftUI

extension View {
    func storeNotice(_ notice: Showing<StoreNotice>, onRespond: @escaping (StoreNotice) -> Void) -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) {
            if case .shown(let notice) = notice {
                StoreNoticeBar(notice: notice, onRespond: { onRespond(notice) })
            }
        }
    }
}

private struct StoreNoticeBar: View {
    let notice: StoreNotice
    let onRespond: () -> Void

    var body: some View {
        HStack(spacing: Layout.gap) {
            Text(notice.text)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier(AccessibilityID.noticeText)
            Button(action: onRespond) {
                Text(response)
                    .underline()
                    .frame(minHeight: Layout.height)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(AccessibilityID.noticeAction)
        }
        .font(Typeface.message)
        .foregroundStyle(Palette.surface)
        .padding(.horizontal, Layout.side)
        .background(RoundedRectangle(cornerRadius: Layout.height / 2).fill(Palette.ink))
        .padding(.horizontal, ListLayout.side)
        .padding(.vertical, Layout.around)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.notice)
        .onChange(of: notice, initial: true) { _, notice in
            AccessibilityNotification.Announcement(notice.text).post()
        }
    }

    private var response: String {
        switch notice.remedy {
        case .tryAgain: "Try again"
        case .dismiss: "OK"
        }
    }
}

private enum Layout {
    static let height: CGFloat = 52
    static let side: CGFloat = 22
    static let gap: CGFloat = 12
    static let around: CGFloat = 8
}
