enum Event: String {
    case appLaunched = "app.launched"
    case noteSaved = "note.saved"
    case pageBuilt = "page.built"
    case searchQueried = "search.queried"
}

enum Field {
    case durationMs(Int)

    var pair: String {
        switch self {
        case .durationMs(let milliseconds): "note.op.duration_ms=\(milliseconds)"
        }
    }
}
