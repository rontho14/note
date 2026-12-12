import Foundation
import NoteCore
import NoteStore

@main
enum NoteInvariants {
    static func main() async {
        let arguments = CommandLine.arguments.dropFirst()
        guard arguments.count == 1, let container = arguments.first else {
            report("usage: NoteInvariants <app data container>")
            exit(1)
        }
        let database = NoteDatabase.location(
            inApplicationSupport: URL(filePath: container).appending(components: "Library", "Application Support"))
        do {
            let violations = try await NoteDatabase.invariantViolations(inDatabaseAt: database)
            for violation in violations {
                report("\(violation) in \(database.path)")
            }
            exit(violations.isEmpty ? 0 : 1)
        } catch {
            report("NoteInvariants: \(database.path): \(error)")
            exit(1)
        }
    }

    private static func report(_ line: String) {
        FileHandle.standardError.write(Data("\(line)\n".utf8))
    }
}
