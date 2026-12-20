import SwiftUI

/// Sheet "Diagnose": the technical details of connection and download. Placeholder until the
/// sheet is built.
struct DiagnosticsView: View {
    let model: AppModel

    var body: some View {
        PageScroll {
            Text("Diagnose")
                .serif(30, relativeTo: .title)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 14)
            PageFooter()
        }
    }
}
