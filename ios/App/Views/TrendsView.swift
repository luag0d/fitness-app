import BandKit
import SwiftUI

/// Analyse: one metric large over 7, 28 or 90 days, the others below. Placeholder until the
/// page is built.
struct TrendsView: View {
    let model: AppModel
    let profile: Profile
    /// The metric shown large; other pages set it via `Navigator.select`.
    @Binding var selected: Metric
    let navigator: Navigator

    var body: some View {
        PageScroll {
            PageHeader(date: Date().formatted(.dateTime.day().month(.abbreviated)),
                       sample: "Beispielwerte", model: model, navigator: navigator)
            PageFooter()
        }
    }
}
