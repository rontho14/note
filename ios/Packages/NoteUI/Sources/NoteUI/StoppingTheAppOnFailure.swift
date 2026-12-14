func stoppingTheAppOnFailure(_ change: () async throws -> Void) async {
    do {
        try await change()
    } catch {
        fatalError("The notes couldn't be loaded or stored: \(error)")
    }
}

func startNotesChange(_ change: @escaping () async throws -> Void) {
    Task { await stoppingTheAppOnFailure(change) }
}
