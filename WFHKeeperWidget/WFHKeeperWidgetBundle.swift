import WidgetKit
import SwiftUI

@main
struct WFHKeeperWidgetBundle: WidgetBundle {
    var body: some Widget {
        WFHKeeperWidget()
        PomodoroLiveActivity()
    }
}