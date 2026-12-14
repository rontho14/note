enum StoreRead<Value> {
    case reading
    case read(Value)

    func map<Transformed>(_ transform: (Value) -> Transformed) -> StoreRead<Transformed> {
        switch self {
        case .reading: .reading
        case .read(let value): .read(transform(value))
        }
    }
}

extension StoreRead: Equatable where Value: Equatable {}
