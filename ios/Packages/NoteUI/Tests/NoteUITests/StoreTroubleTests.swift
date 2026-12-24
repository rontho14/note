import NoteCore
import Testing

@testable import NoteUI

@MainActor
struct StoreTroubleTests {
    let trouble = StoreTrouble()

    @Test func failedUpkeepShowsUntilTryingAgainWorks() async throws {
        var phone = NoteStorageError?.some(.phoneIsFull)
        var attempts = 0
        await trouble.runUpkeep(.purge) {
            attempts += 1
            if let error = phone {
                throw error
            }
        }
        let notice = StoreNotice(failed: .purging, error: .phoneIsFull)
        #expect(trouble.notice == .shown(notice))

        phone = nil
        trouble.respond(to: notice)

        try await waitUntil { attempts == 2 }
        #expect(trouble.notice == .hidden)
    }

    @Test func upkeepThatSucceedsClearsItsOwnFailureAndNoOther() async {
        await trouble.runUpkeep(.list) { throw NoteStorageError.sqlite(resultCode: 11) }

        await trouble.runUpkeep(.search) {}
        #expect(trouble.notice == .shown(StoreNotice(failed: .reading, error: .sqlite(resultCode: 11))))

        await trouble.runUpkeep(.list) {}
        #expect(trouble.notice == .hidden)
    }

    @Test func aFailedTapIsDismissedAndNeverRepeated() async {
        var attempts = 0
        await trouble.runTap(.changing) {
            attempts += 1
            throw NoteStorageError.phoneIsFull
        }
        let notice = StoreNotice(failed: .changing, error: .phoneIsFull)
        #expect(trouble.notice == .shown(notice))

        trouble.respond(to: notice)

        await Task.yield()
        #expect(trouble.notice == .hidden)
        #expect(attempts == 1)
    }

    @Test func aNoticeNamesAnUnknownErrorByItsCodeAndNeverItsWords() async throws {
        await trouble.runTap(.opening) { throw Talkative(words: "private words") }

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
