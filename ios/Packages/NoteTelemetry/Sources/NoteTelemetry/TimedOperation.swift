public struct TimedOperation: Sendable {
    static let appLaunch = TimedOperation(name: "app.launch", completed: .appLaunched)
    public static let noteSave = TimedOperation(name: "note.save", completed: .noteSaved)
    public static let pageBuild = TimedOperation(name: "page.build", completed: .pageBuilt)
    public static let searchQuery = TimedOperation(name: "search.query", completed: .searchQueried)

    let name: StaticString
    let completed: Event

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
