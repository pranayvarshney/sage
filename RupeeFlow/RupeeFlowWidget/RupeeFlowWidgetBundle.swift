import WidgetKit
import SwiftUI

@main
struct RupeeFlowWidgetBundle: WidgetBundle {
    var body: some Widget {
        RupeeFlowWidget()
        RupeeFlowWidgetControl()
        TransactionLiveActivity()
    }
}
