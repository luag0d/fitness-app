import SwiftUI

/// Sheet "Erholung": recovery with HRV and resting heart rate against the own range.
/// Placeholder until the sheet is built.
struct RecoverySheet: View {
    let navigator: Navigator
    let onClose: () -> Void

    var body: some View {
        PageScroll {
            SheetHeader(title: "Erholung", onClose: onClose)
            PageFooter()
        }
    }
}

/// Sheet "Belastung heute": strain against the own average. Placeholder until the sheet is
/// built.
struct StrainSheet: View {
    let navigator: Navigator
    let onClose: () -> Void

    var body: some View {
        PageScroll {
            SheetHeader(title: "Belastung heute", onClose: onClose)
            PageFooter()
        }
    }
}
