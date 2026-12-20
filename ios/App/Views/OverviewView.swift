import BandKit
import SwiftUI

/// Übersicht: the day at a glance. Placeholder until the page is built.
struct OverviewView: View {
    let model: AppModel
    let profile: Profile
    let navigator: Navigator

    var body: some View {
        PageScroll {
            PageHeader(date: Date().formatted(.dateTime.weekday(.wide).day().month(.wide)),
                       sample: "Beispielwerte", model: model, navigator: navigator)
            PageFooter()
        }
    }
}
