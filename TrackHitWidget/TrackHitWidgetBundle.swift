import SwiftUI
import WidgetKit

@main
struct TrackHitWidgetBundle: WidgetBundle {
    init() {
        WidgetFonts.register()
    }

    var body: some Widget {
        TrackHitWorkoutLiveActivity()
        TrackHitConsistencyWidget()
    }
}
