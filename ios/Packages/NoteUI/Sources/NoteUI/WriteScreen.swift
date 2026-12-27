import SwiftUI
import UIKit

struct WriteScreen: View {
    private let place: StripPlace
    private let onKeyboardUp: () -> Void
    private let onLeft: (LeftOn) -> Void
    @Bindable private var model: WriteModel
    @FocusState private var isEditing: Bool
    @Environment(StoreTrouble.self) private var trouble
    @Environment(\.scenePhase) private var scenePhase

    init(
        model: WriteModel, place: StripPlace, onKeyboardUp: @escaping () -> Void,
        onLeft: @escaping (LeftOn) -> Void
    ) {
        self.model = model
        self.place = place
        self.onKeyboardUp = onKeyboardUp
        self.onLeft = onLeft
    }

    var body: some View {
        TextEditor(text: $model.text, selection: $model.selection)
            .textStyle(Typeface.write)
            .foregroundStyle(Palette.ink)
            .tint(Palette.accent)
            .scrollContentBackground(.hidden)
            .focused($isEditing)
            .accessibilityIdentifier(AccessibilityID.writeText)
            .padding(.horizontal, TextMargins.side - Layout.editorSideInset)
            .padding(.top, TextMargins.firstLineTop - Layout.editorTopInset)
            .ignoresSafeArea(.container, edges: .top)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(AccessibilityID.write)
            .task {
                await trouble.runUpkeep(.reopen) { try await model.loadRecentUnsavedNote(now: .now) }
                isEditing = place == .resting
            }
            .task(id: model.text) { await model.storeWhenDue() }
            .onChange(of: model.saveSheet) { _, sheet in
                isEditing = sheet == .hidden && place == .resting
            }
            .onChange(of: place) { _, place in
                isEditing = model.saveSheet == .hidden && place == .resting
                if place == .away {
                    Task { onLeft(await model.leave(now: .now)) }
                }
            }
            .onChange(of: scenePhase) { _, phase in
                switch phase {
                case .background:
                    Task { await model.storeOnLeavingTheApp(now: .now) }
                case .active:
                    Task { await model.returnToForeground(now: .now) }
                default:
                    break
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in
                onKeyboardUp()
            }
    }
}

private enum Layout {
    static let editorSideInset: CGFloat = 5
    static let editorTopInset: CGFloat = 8
}
