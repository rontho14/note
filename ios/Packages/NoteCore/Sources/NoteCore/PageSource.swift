/// What a page is built from: a note's text and its title, which is stored beside the text and kept as typed.
public struct PageSource: Sendable {
    public let text: String
    public let title: String?

    public init(text: String, title: String?) {
        self.text = text
        self.title = title
    }

    /// Whether `other` would build the same page: the same text byte for byte, and the same title.
    public func matches(_ other: PageSource) -> Bool {
        text.isSameText(as: other.text) && title == other.title
    }
}
