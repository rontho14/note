import Foundation

public enum Fuzz {
    public static func run(
        usualIterations: UInt64, _ check: (inout SeededRandom) async throws -> Void
    ) async throws {
        let firstSeed = try setting("FUZZ_SEED", usually: 7)
        for iteration in 0..<(try setting("FUZZ_ITERATIONS", usually: usualIterations)) {
            let seed = firstSeed &+ iteration
            var random = SeededRandom(seed: seed)
            do {
                try await check(&random)
            } catch {
                throw FailedIteration(seed: seed, error: error)
            }
        }
    }

    private static func setting(_ name: String, usually usual: UInt64) throws -> UInt64 {
        guard let typed = ProcessInfo.processInfo.environment[name] else {
            return usual
        }
        guard let number = UInt64(typed) else {
            throw NotANumber(setting: name, typed: typed)
        }
        return number
    }
}

private struct FailedIteration: Error, CustomStringConvertible {
    let seed: UInt64
    let error: any Error

    var description: String {
        "FUZZ_SEED=\(seed) FUZZ_ITERATIONS=1 repeats this failure: \(error)"
    }
}

private struct NotANumber: Error {
    let setting: String
    let typed: String
}
