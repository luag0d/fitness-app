import SwiftUI

/// Sheet "Daten und Export": storage, last export, export and measurement report.
/// Placeholder until the sheet is built.
struct DataExportView: View {
    let model: AppModel

    var body: some View {
        PageScroll {
            Text("Daten und Export")
                .serif(30, relativeTo: .title)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 14)
            PageFooter()
        }
    }
}
