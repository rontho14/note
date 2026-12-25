import NoteCore
import SwiftUI

struct TrashSheet: View {
    let model: DrawersModel
    @Environment(StoreTrouble.self) private var trouble

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("Trash")
                    .font(Typeface.sheetHeading)
                    .foregroundStyle(Palette.ink)
                Spacer(minLength: Layout.gap)
                AsideText("kept for \(TrashExpiry.keptForDays) days")
            }
            .padding(.bottom, Layout.headerBottom)
            TimelineView(.everyMinuteFromNow) { context in
                if case .read(let trash) = model.trash(listedAt: context.date) {
                    notes(trash, now: context.date)
                }
            }
        }
        .padding(.horizontal, ListLayout.side)
        .padding(.top, Layout.top)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .storeNotice(trouble.notice, onRespond: trouble.respond)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.trash)
        .presentationDetents([.medium, .large])
        .presentationBackground(Palette.surface)
        .presentationCornerRadius(Layout.corner)
    }

    @ViewBuilder private func notes(_ trash: [TrashedNoteSummary], now: Date) -> some View {
        if trash.isEmpty {
            AsideText("Nothing in the trash.")
                .accessibilityIdentifier(AccessibilityID.trashEmpty)
        } else {
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(trash) { note in
                        row(note, now: now)
                        Palette.hairline.frame(height: 1)
                    }
                }
            }
        }
    }

    private func row(_ note: TrashedNoteSummary, now: Date) -> some View {
        HStack(alignment: .top, spacing: Layout.gap) {
            NoteLines(summary: note.summary)
            VStack(alignment: .trailing, spacing: 0) {
                Text(daysLeft(note, now: now))
                    .font(Typeface.date)
                    .foregroundStyle(Palette.second)
                    .frame(height: NoteLinesLayout.main)
                Button {
                    trouble.startTap(.changing) { try await model.restore(note) }
                } label: {
                    Text("Restore")
                        .font(Typeface.preview)
                        .foregroundStyle(Palette.accentText)
                        .touchTarget(alignment: .trailing)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Restore \(note.summary.titleOrPreview)")
                .accessibilityIdentifier(AccessibilityID.trashRestore(note.id))
                .frame(height: NoteLinesLayout.main)
            }
        }
        .padding(.vertical, ListLayout.rowPadding)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.trashRow(note.id))
    }

    private func daysLeft(_ note: TrashedNoteSummary, now: Date) -> String {
        let days = TrashExpiry.daysLeft(trashedAt: note.trashedAt, now: now)
        return days == 1 ? "1 day" : "\(days) days"
    }
}

private enum Layout {
    static let top: CGFloat = 26
    static let corner: CGFloat = 8
    static let gap: CGFloat = 12
    static let headerBottom: CGFloat = 12
}
