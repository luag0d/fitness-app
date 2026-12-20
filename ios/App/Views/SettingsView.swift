import SwiftUI

/// Sheet "Profil und Ziele": goals, details about the user and the values derived from
/// them. Placeholder until the sheet is built.
struct SettingsView: View {
    let store: ProfileStore
    let onDone: () -> Void

    var body: some View {
        PageScroll {
            SheetHeader(title: "Profil und Ziele", onClose: onDone)
            PageFooter()
        }
    }
}
