import NoteTelemetry
import Testing

struct TimedOperationTests {
    struct SearchFailed: Error {}

    @Test func anOperationGivesBackWhatItsBodyGave() async {
        #expect(await TimedOperation.searchQuery.measure { ["milk"] } == ["milk"])
    }

    @Test func anOperationThatFailsPassesItsErrorOn() async {
        await #expect(throws: SearchFailed.self) {
            try await TimedOperation.noteSave.measure { () async throws in throw SearchFailed() }
        }
    }
}
