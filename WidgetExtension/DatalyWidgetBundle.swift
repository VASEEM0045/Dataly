import WidgetKit
import SwiftUI

@main
struct DatalyWidgetBundle: WidgetBundle {
    var body: some Widget {
        RemainingWidget()
        MobileTodayWidget()
        WifiTodayWidget()
    }
}
