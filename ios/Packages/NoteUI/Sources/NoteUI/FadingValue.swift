import Observation

@Observable
final class FadingValue<Value> {
    private(set) var showing = Showing<Value>.hidden
    private let duration: Duration
    private var fading = Task<Void, Never> {}

    init(lasting duration: Duration) {
        self.duration = duration
    }

    func show(_ value: Value) {
        showing = .shown(value)
        resume()
    }

    func pause() {
        fading.cancel()
    }

    func resume() {
        fading.cancel()
        fading = Task {
            do {
                try await Task.sleep(for: duration)
            } catch {
                return
            }
            showing = .hidden
        }
    }

    func clear() {
        fading.cancel()
        showing = .hidden
    }
}

enum Showing<Value> {
    case hidden
    case shown(Value)
}

extension Showing: Equatable where Value: Equatable {}
