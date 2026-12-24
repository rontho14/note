public struct Autosave: Sendable {
    static let delay: Duration = .seconds(2)
    static let longestDelay: Duration = .seconds(10)

    public enum Due: Sendable, Equatable {
        case nothing
        case at(ContinuousClock.Instant)
    }

    private enum Unstored {
        case nothing
        case since(ContinuousClock.Instant)
    }

    public private(set) var due = Due.nothing
    private var unstored = Unstored.nothing

    public init() {}

    public mutating func typed(at now: ContinuousClock.Instant) {
        let first =
            switch unstored {
            case .nothing: now
            case .since(let first): first
            }
        unstored = .since(first)
        due = .at(min(now + Self.delay, first + Self.longestDelay))
    }

    public mutating func startedStoring() {
        unstored = .nothing
        due = .nothing
    }
}
