import BandKit
import SwiftUI

/// Nacht: the last night. Placeholder until the page is built.
struct SleepView: View {
    let model: AppModel
    let profile: Profile
    let navigator: Navigator

    var body: some View {
        PageScroll {
            PageHeader(date: "Nacht auf \(Date().formatted(.dateTime.weekday(.wide)))",
                       sample: "Beispielwerte", model: model, navigator: navigator)
            PageFooter()
        }
    }
}
