/// An operation the app times. Each is a signpost interval, and one that completes logs its event with its duration.
public struct TimedOperation: Sendable {
    static let appLaunch = TimedOperation(name: "app.launch", completed: .appLaunched)
    /// A note's save. Only a save that completes logs `note.saved`.
    public static let noteSave = TimedOperation(name: "note.save", completed: .noteSaved)
    /// Building a note's page for view. It times the build alone, which starts on every drag off write, not the flick
    /// until the page is on screen.
    public static let pageBuild = TimedOperation(name: "page.build", completed: .pageBuilt)
    /// One search, the pass as typed and the close-word pass together. Only a search that completes logs
    /// `search.queried`.
    public static let searchQuery = TimedOperation(name: "search.query", completed: .searchQueried)

    let name: StaticString
    let completed: Event

    /// Runs `body` inside an interval for this operation, which logs its event only when `body` returns.
    public func measure<Result>(_ body: () async throws -> Result) async rethrows -> Result {
        let interval = Telemetry.begin(self)
        let result: Result
        do {
            result = try await body()
        } catch {
            interval.abandon()
            throw error
        }
        _ = interval.end()
        return result
    }
}
