public enum TextOnScreen: Sendable {
    case typed(String, caret: String.Index)
    case erased
}
