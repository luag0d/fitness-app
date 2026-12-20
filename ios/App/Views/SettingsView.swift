import BandKit
import SwiftUI
import UIKit

/// Sheet "Profil und Ziele": goals, details about the user and the values derived from them.
/// Every change is saved at once. The derived values are own approximations after
/// docs/berechnungsgrundlagen.md, section "Profilangaben".
struct SettingsView: View {
    let store: ProfileStore
    /// Closes the sheet; nil when pushed inside the band sheet, which has a back button.
    let onDone: (() -> Void)?

    @Environment(\.palette) private var palette

    var body: some View {
        let profile = store.profile
        let year = ProfileStore.currentYear
        PageScroll {
            SheetHeader(title: "Profil und Ziele", onClose: onDone == nil ? nil : {
                hideKeyboard()
                onDone?()
            })
            goals(profile, year: year)
            about(profile, year: year)
            derived(profile, year: year)
            if let error = store.problem {
                Text(error)
                    .font(.note)
                    .foregroundStyle(palette.accent)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 12)
            }
            PageFooter(text: "Deine Angaben bleiben auf diesem iPhone.")
        }
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Fertig") { hideKeyboard() }
            }
        }
    }

    @ViewBuilder private func goals(_ profile: Profile, year: Int) -> some View {
        SectionTitle("Ziele")
        NumberField(label: "Schlafziel", unit: "h",
                    value: Binding(get: { store.profile.sleepGoalHours },
                                   set: { value in if let value { store.update { $0.sleepGoalHours = value } } }),
                    range: Profile.sleepGoalRange, fractionDigits: 1, optional: false, showsRule: false)
        NumberField(label: "Bewegung pro Woche", unit: "min",
                    value: Binding(get: { Double(store.profile.weeklyActivityGoalMinutes) },
                                   set: { value in
                                       if let value { store.update { $0.weeklyActivityGoalMinutes = Int(value) } }
                                   }),
                    range: Double(Profile.weeklyActivityGoalRange.lowerBound)...Double(Profile.weeklyActivityGoalRange.upperBound),
                    optional: false)
        SwitchRow(label: "Maximalpuls selbst festlegen",
                  isOn: Binding(
                      get: { store.profile.maxHeartRateOverride != nil },
                      set: { on in
                          store.update { profile in
                              if on {
                                  profile.maxHeartRateOverride = ProfileEstimates.suggestedMaxHeartRateOverride(
                                      profile: profile, year: year)
                              } else {
                                  profile.maxHeartRateOverride = nil
                              }
                          }
                      }
                  ),
                  detail: "zum Beispiel aus einem Belastungstest")
        if profile.maxHeartRateOverride != nil {
            NumberField(label: "Eigener Maximalpuls", unit: "/min",
                        value: Binding(get: { store.profile.maxHeartRateOverride.map(Double.init) },
                                       set: { value in
                                           if let value { store.update { $0.maxHeartRateOverride = Int(value) } }
                                       }),
                        range: Double(Profile.maxHeartRateRange.lowerBound)...Double(Profile.maxHeartRateRange.upperBound),
                        optional: false)
        }
    }

    @ViewBuilder private func about(_ profile: Profile, year: Int) -> some View {
        SectionTitle("Über dich")
        VStack(alignment: .leading, spacing: 8) {
            Text("Geschlecht")
                .font(.item)
            SegmentedControl(options: [(value: Sex.female, label: "weiblich"),
                                       (value: Sex.male, label: "männlich"),
                                       (value: Sex.unspecified, label: "keine Angabe")],
                             selection: Binding(get: { store.profile.sex },
                                                set: { sex in store.update { $0.sex = sex } }),
                             label: "Geschlecht")
        }
        .padding(.vertical, 10)
        NumberField(label: "Geburtsjahr",
                    unit: profile.age(inYear: year).map { "\($0) J." } ?? "",
                    value: Binding(get: { store.profile.birthYear.map(Double.init) },
                                   set: { value in store.update { $0.birthYear = value.map { Int($0) } } }),
                    range: Double(year - Profile.ageRange.upperBound)...Double(year - Profile.ageRange.lowerBound))
        NumberField(label: "Größe", unit: "cm",
                    value: Binding(get: { store.profile.heightCm },
                                   set: { value in store.update { $0.heightCm = value } }),
                    range: Profile.heightRange)
        NumberField(label: "Gewicht", unit: "kg",
                    value: Binding(get: { store.profile.weightKg },
                                   set: { value in store.update { $0.weightKg = value } }),
                    range: Profile.weightRange, fractionDigits: 1)
    }

    @ViewBuilder private func derived(_ profile: Profile, year: Int) -> some View {
        let maxRate = ProfileEstimates.effectiveMaxHeartRate(profile: profile, year: year)
        let resting = ProfileEstimates.assumedRestingHeartRate
        let moderate = maxRate.map {
            ProfileEstimates.reserveThreshold(fraction: ProfileEstimates.moderateFraction, resting: resting, max: $0)
        }
        // Rounded to 10 kcal: the formula is not more precise than that.
        let restingRate = ProfileEstimates.basalMetabolicRate(profile: profile, year: year).map { ($0 / 10).rounded() * 10 }
        SectionTitle("Aus dem Profil berechnet")
        ListRow(label: "Maximalpuls",
                value: maxRate.map { "\(DisplayFormat.number($0)) /min" } ?? "–",
                detail: profile.maxHeartRateOverride == nil
                    ? "aus dem Alter, für Pulszonen und Belastung" : "selbst festgelegt",
                showsRule: false)
        ListRow(label: "Moderate Bewegung ab",
                value: moderate.map { "\(DisplayFormat.number($0)) /min" } ?? "–",
                detail: "40 % der Pulsreserve, mit Ruhepuls \(DisplayFormat.number(resting)), bis die App ihn misst")
        ListRow(label: "Ruheumsatz (nach Mifflin)",
                value: restingRate.map { "\(DisplayFormat.number($0)) kcal" } ?? "–",
                detail: "pro Tag, aus Geschlecht, Alter, Größe und Gewicht")
        Note(missingHint(profile)
            + "Das Geschlecht fließt außerdem in die Gewichtung der Belastung ein. Erholung, HRV und Schlaf nutzen diese Angaben nicht, dort zählt nur der Vergleich mit dir selbst.")
    }

    private func missingHint(_ profile: Profile) -> String {
        var missing: [String] = []
        if profile.birthYear == nil { missing.append("Geburtsjahr") }
        if profile.heightCm == nil { missing.append("Größe") }
        if profile.weightKg == nil { missing.append("Gewicht") }
        guard !missing.isEmpty else { return "" }
        return "Ohne \(missing.joined(separator: ", ")) fehlen einzelne Werte. "
    }

    private func hideKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}
