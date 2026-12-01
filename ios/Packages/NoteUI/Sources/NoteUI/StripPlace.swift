/// Where the strip rests, as a screen sees it.
enum StripPlace: Equatable {
    case resting
    /// The strip rests on the screen that shows this one's note, so this screen isn't left, and its keyboard is down.
    case shownBesideResting
    case away
}
