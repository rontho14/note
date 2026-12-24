import NoteTelemetry
import NoteUI
import SwiftUI

@main
struct NoteApp: App {
    private let launch = LaunchMeasurement.begin()
    @State private var opening = StoreOpening.attempt()

    var body: some Scene {
        WindowGroup {
            switch opening {
            case .opened(let storage):
                ScreenStrip(storage: storage, onKeyboardUp: { launch.recordLaunched() })
            case .failed(let error, let files):
                UnopenedScreen(error: error, files: files, onTryAgain: { opening = .attempt() })
            }
        }
    }
}
