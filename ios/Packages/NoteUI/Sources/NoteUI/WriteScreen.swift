import NoteCore
import SwiftUI
import UIKit

struct WriteScreen: View {
    private let place: StripPlace
    private let onKeyboardUp: () -> Void
    private let onLeftOnSaved: (NoteID) -> Void
    @Bindable private var model: WriteModel
    @FocusState private var isEditing: Bool
    @Environment(\.scenePhase) private var scenePhase

    init(
        model: WriteModel, place: StripPlace, onKeyboardUp: @escaping () -> Void,
        onLeftOnSaved: @escaping (NoteID) -> Void
    ) {
        self.model = model
        self.place = place
        self.onKeyboardUp = onKeyboardUp
        self.onLeftOnSaved = onLeftOnSaved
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
                await stoppingTheAppOnFailure { try await model.loadRecentUnsavedNote(now: .now) }
                isEditing = place == .resting
            }
            .task(id: model.text) {
                do {
                    try await Task.sleep(for: Autosave.delay)
                } catch {
                    return
                }
                await stoppingTheAppOnFailure { try await model.storeText(now: .now) }
            }
            .onChange(of: model.saveSheet) { _, sheet in
                isEditing = sheet == .down && place == .resting
            }
            .onChange(of: place) { _, place in
                isEditing = place == .resting
                if place == .away {
                    startNotesChange {
                        if case .savedNote(let saved) = try await model.leave(now: .now) {
                            onLeftOnSaved(saved)
                        }
                    }
                }
            }
            .onChange(of: scenePhase) { _, phase in
                switch phase {
                case .background:
                    startNotesChange { try await model.storeOnLeavingTheApp(now: .now) }
                case .active:
                    startNotesChange { try await model.returnToForeground(now: .now) }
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
