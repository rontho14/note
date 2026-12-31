import SwiftUI

struct TrashButton: View {
    let count: Int
    let lid: TrashLid
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: Layout.countGap) {
                TrashIcon(openness: lid.openness)
                    .stroke(lid.ink, style: .icon)
                    .frame(width: lid.icon, height: lid.icon)
                if count > 0, lid == .closed {
                    Text(count, format: .number)
                        .font(Typeface.label)
                        .foregroundStyle(lid.ink)
                }
            }
            .frame(width: lid.size, height: lid.size)
            .background(Circle().fill(lid.fill))
            .overlay { Circle().stroke(lid.border, lineWidth: 1) }
            .contentShape(Circle())
            .frame(width: TrashLid.closed.size, height: TrashLid.closed.size)
        }
        .buttonStyle(.plain)
        .animation(.easeOut, value: lid)
        .accessibilityLabel("Trash")
        .accessibilityValue(count > 0 ? Text(count, format: .number) : Text(""))
        .accessibilityIdentifier(AccessibilityID.drawersTrash)
    }
}

enum TrashLid {
    case closed
    case open

    fileprivate var openness: CGFloat {
        switch self {
        case .closed: 0
        case .open: 1
        }
    }

    fileprivate var size: CGFloat {
        switch self {
        case .closed: 52
        case .open: 72
        }
    }

    fileprivate var icon: CGFloat {
        switch self {
        case .closed: 20
        case .open: 32
        }
    }

    fileprivate var ink: Color {
        switch self {
        case .closed: Palette.second
        case .open: Palette.surface
        }
    }

    fileprivate var fill: Color {
        switch self {
        case .closed: Palette.surface
        case .open: Palette.accent
        }
    }

    fileprivate var border: Color {
        switch self {
        case .closed: Palette.hairline
        case .open: Palette.accent
        }
    }
}

enum TrashPlace: Equatable {
    case notShown
    case shown(CGRect)

    func isNear(_ finger: CGPoint) -> Bool {
        switch self {
        case .notShown: false
        case .shown(let button): button.insetBy(dx: -Layout.reach, dy: -Layout.reach).contains(finger)
        }
    }
}

private enum Layout {
    static let reach: CGFloat = 36
    static let countGap: CGFloat = 1
}
