import Testing

@testable import NoteCore

struct AutosaveTests {
    let start = ContinuousClock.now
    var autosave = Autosave()

    @Test mutating func eachKeystrokePutsTheStoreOffUntilTypingPauses() {
        autosave.typed(at: start)
        autosave.typed(at: start + .seconds(1))

        #expect(autosave.due == .at(start + .seconds(1) + Autosave.delay))
    }

    @Test mutating func typingWithNoPauseIsStoredWithinTheLongestDelayOfItsFirstKeystroke() {
        for second in 0..<20 {
            autosave.typed(at: start + .seconds(second))
        }

        #expect(autosave.due == .at(start + Autosave.longestDelay))
    }

    @Test mutating func theLongestDelayCountsAgainFromTheFirstKeystrokeAfterAStore() {
        autosave.typed(at: start)
        autosave.startedStoring()
        #expect(autosave.due == .nothing)

        autosave.typed(at: start + .seconds(9))

        #expect(autosave.due == .at(start + .seconds(9) + Autosave.delay))
    }
}
