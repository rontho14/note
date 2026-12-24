import Foundation
import NoteCore
import NoteStore

enum StoreOpening {
    case opened(any NoteStorage)
    case failed(NoteStorageError, files: [URL])

    static func attempt() -> StoreOpening {
        do throws(NoteStorageError) {
            return attempt(at: try NoteDatabase.defaultLocation(fileManager: .default))
        } catch {
            return .failed(error, files: [])
        }
    }

    private static func attempt(at location: URL) -> StoreOpening {
        do throws(NoteStorageError) {
            #if E2E
                return .opened(try E2EHooks.openStorage(at: location))
            #else
                return .opened(try NoteDatabase.openOnDisk(at: location))
            #endif
        } catch {
            return .failed(error, files: NoteDatabase.filesHoldingNotes(at: location))
        }
    }
}
