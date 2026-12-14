import Foundation
import SwiftUI

extension TimelineSchedule where Self == PeriodicTimelineSchedule {
    static var everyMinuteFromNow: PeriodicTimelineSchedule {
        .periodic(from: .now, by: 60)
    }
}
