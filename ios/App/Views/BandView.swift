import SwiftUI

/// Sheet "Armband": connection, sync, last syncs and the way to data, profile and diagnosis.
/// Placeholder until the sheet is built.
struct BandView: View {
    let model: AppModel
    let profileStore: ProfileStore
    let onClose: () -> Void

    var body: some View {
        PageScroll {
            SheetHeader(title: "WHOOP 4.0", onClose: onClose)
            PageFooter()
        }
    }
}
