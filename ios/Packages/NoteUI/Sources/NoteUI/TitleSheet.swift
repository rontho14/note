import SwiftUI

struct TitleSheet<UnderTitle: View, BesideSave: View>: View {
    let identifiers: SheetID
    let onSave: (String) -> Void
    let onDismiss: () -> Void
    let underTitle: UnderTitle
    let besideSave: BesideSave
    @State private var title: String
    @State private var dragDown: CGFloat = 0
    @FocusState private var isTitleFocused: Bool

    init(
        title: String, identifiers: SheetID, onSave: @escaping (String) -> Void, onDismiss: @escaping () -> Void,
        @ViewBuilder underTitle: () -> UnderTitle = { EmptyView() },
        @ViewBuilder besideSave: () -> BesideSave = { EmptyView() }
    ) {
        _title = State(initialValue: title)
        self.identifiers = identifiers
        self.onSave = onSave
        self.onDismiss = onDismiss
        self.underTitle = underTitle()
        self.besideSave = besideSave()
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Palette.scrim
                .ignoresSafeArea()
                .onTapGesture(perform: onDismiss)
                .accessibilityAddTraits(.isButton)
                .accessibilityIdentifier(identifiers.scrim)
            sheet
        }
    }

    private var sheet: some View {
        VStack(spacing: 0) {
            titleField
            underTitle
            HStack(spacing: Layout.buttonGap) {
                besideSave
                saveButton
            }
            .padding(.top, Layout.rowTop)
        }
        .padding(.horizontal, Layout.side)
        .padding(.top, Layout.side)
        .padding(.bottom, Layout.bottom)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: Layout.corner, topTrailingRadius: Layout.corner)
                .fill(Palette.surface)
                .ignoresSafeArea(.container, edges: .bottom)
        )
        .offset(y: dragDown)
        .gesture(dragToDismiss)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(identifiers.sheet)
        .accessibilityAction(.escape, onDismiss)
        .onAppear { isTitleFocused = true }
    }

    private var dragToDismiss: some Gesture {
        DragGesture()
            .onChanged { drag in dragDown = max(drag.translation.height, 0) }
            .onEnded { drag in
                if drag.predictedEndTranslation.height > Layout.dragThatDismisses {
                    onDismiss()
                } else {
                    withAnimation { dragDown = 0 }
                }
            }
    }

    private var titleField: some View {
        TextField(
            "", text: $title, prompt: Text("Title").font(Typeface.titlePlaceholder).foregroundStyle(Palette.second)
        )
        .font(Typeface.titleField)
        .foregroundStyle(Palette.ink)
        .tint(Palette.accent)
        .submitLabel(.done)
        .onSubmit { onSave(title) }
        .focused($isTitleFocused)
        .frame(height: Layout.fieldHeight)
        .overlay(alignment: .bottom) { Palette.hairline.frame(height: 1) }
        .accessibilityIdentifier(identifiers.title)
    }

    private var saveButton: some View {
        Button {
            onSave(title)
        } label: {
            PillLabel(words: "Save", look: .filled)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifiers.confirm)
    }
}

private enum Layout {
    static let side: CGFloat = 26
    static let bottom: CGFloat = 34
    static let corner: CGFloat = 8
    static let fieldHeight: CGFloat = 54
    static let rowTop: CGFloat = 6
    static let buttonGap: CGFloat = 10
    static let dragThatDismisses = (side + fieldHeight + rowTop + PillLabel.height + bottom) / 2
}
