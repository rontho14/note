import NoteCore
import Testing

@testable import NoteUI

@MainActor
struct StoreTroubleTests {
    let trouble = StoreTrouble()

    @Test func aFailureShowsUntilTryingAgainWorks() async throws {
        var phone = NoteStorageError?.some(.phoneIsFull)
        var attempts = 0
        await trouble.run(.change) {
            attempts += 1
            if let error = phone {
                throw error
            }
        }
        #expect(trouble.notice == .shown(StoreNotice(failed: .changing, error: .phoneIsFull)))

        phone = nil
        trouble.tryAgain()

        try await waitUntil { attempts == 2 }
        #expect(trouble.notice == .hidden)
    }

    @Test func workThatSucceedsClearsItsOwnFailureAndNoOther() async {
        await trouble.run(.list) { throw NoteStorageError.sqlite(resultCode: 11) }

        await trouble.run(.search) {}
        #expect(trouble.notice == .shown(StoreNotice(failed: .reading, error: .sqlite(resultCode: 11))))

        await trouble.run(.list) {}
        #expect(trouble.notice == .hidden)
    }

    @Test func aNoticeNamesAnUnknownErrorByItsCodeAndNeverItsWords() async throws {
        await trouble.run(.open) { throw Talkative(words: "private words") }

        guard case .shown(let notice) = trouble.notice else {
            Issue.record("the failure never showed")
            return
        }
        #expect(!notice.text.contains("private"))
    }
}

private struct Talkative: Error, CustomStringConvertible {
    let words: String
    var description: String { words }
}
