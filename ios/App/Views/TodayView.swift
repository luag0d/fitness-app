import BandKit
import SwiftUI

/// Tag: recovery, pulse today, strain, movement and activation. Placeholder until the page
/// is built.
struct TodayView: View {
    let model: AppModel
    let profile: Profile
    /// Section to scroll to after a jump from another page; set back to nil once done.
    @Binding var anchor: DayAnchor?
    let navigator: Navigator

    var body: some View {
        PageScroll {
            PageHeader(date: Date().formatted(.dateTime.weekday(.wide).day().month(.wide)),
                       sample: "Beispielwerte", model: model, navigator: navigator)
            PageFooter()
        }
    }
}
