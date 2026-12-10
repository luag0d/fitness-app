import BandKit
import SwiftUI
import UIKit

/// Profile and goals. The values derived from them are shown right away; they are own
/// approximations after docs/berechnungsgrundlagen.md, section "Profilangaben".
struct SettingsView: View {
    let store: ProfileStore
    let onDone: () -> Void

    var body: some View {
        let profile = store.profile
        let year = ProfileStore.currentYear
        NavigationStack {
            ScreenScroll {
                ScreenHeader(subtitle: "Profil und Ziele", title: "Einstellungen") {
                    Button("Fertig") {
                        hideKeyboard()
                        onDone()
                    }
                    .font(.button)
                    .foregroundStyle(Theme.onColor)
                    .padding(.horizontal, 18)
                    .frame(height: 44)
                    .background(Theme.text, in: Capsule())
                }
                aboutCard(profile, year: year)
                derivedCard(profile, year: year)
                goalsCard(profile, year: year)
                if let error = store.saveError {
                    Text(error)
                        .font(.note)
                        .foregroundStyle(Theme.rose)
                }
                FootNote(text: "Deine Angaben bleiben auf diesem iPhone.")
            }
            .scrollDismissesKeyboard(.interactively)
            .toolbar(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Fertig") { hideKeyboard() }
                }
            }
        }
    }

    private func aboutCard(_ profile: Profile, year: Int) -> some View {
        Card(spacing: 0) {
            sectionTitle("Über dich")
            VStack(alignment: .leading, spacing: 8) {
                Text("Geschlecht")
                    .font(.rowLabel)
                    .foregroundStyle(Theme.text)
                SegmentedControl(options: [(Sex.female, "weiblich"), (Sex.male, "männlich"), (Sex.unspecified, "keine Angabe")],
                                 selection: Binding(get: { store.profile.sex },
                                                    set: { sex in store.update { $0.sex = sex } }),
                                 label: "Geschlecht")
            }
            .padding(.top, 8)
            .padding(.bottom, 14)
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
    }

    private func derivedCard(_ profile: Profile, year: Int) -> some View {
        let maxRate = ProfileEstimates.effectiveMaxHeartRate(profile: profile, year: year)
        let resting = ProfileEstimates.assumedRestingHeartRate
        let moderate = maxRate.map {
            ProfileEstimates.reserveThreshold(fraction: ProfileEstimates.moderateFraction, resting: resting, max: $0)
        }
        let bmr = ProfileEstimates.basalMetabolicRate(profile: profile, year: year)
        return Card(spacing: 0) {
            sectionTitle("Daraus berechnet")
            SettingsRow(label: "Maximalpuls",
                        detail: profile.maxHeartRateOverride == nil
                            ? "aus dem Alter, für Pulszonen und Belastung" : "selbst festgelegt",
                        showsSeparator: false) {
                RowValue(text: maxRate.map { "\(DisplayFormat.number($0)) /min" } ?? "–")
            }
            SettingsRow(label: "Moderate Bewegung ab",
                        detail: "40 % der Pulsreserve, mit Ruhepuls \(DisplayFormat.number(resting)), bis die App ihn misst") {
                RowValue(text: moderate.map { "\(DisplayFormat.number($0)) /min" } ?? "–")
            }
            SettingsRow(label: "Grundumsatz", detail: "aus Geschlecht, Alter, Größe und Gewicht") {
                RowValue(text: bmr.map { "\(DisplayFormat.number($0)) kcal" } ?? "–")
            }
            CardNote(text: missingHint(profile)
                + "Das Geschlecht fließt außerdem in die Gewichtung der Belastung ein. Erholung, HRV und Schlaf nutzen diese Angaben nicht, dort zählt nur der Vergleich mit dir selbst.")
                .padding(.top, 10)
        }
    }

    private func goalsCard(_ profile: Profile, year: Int) -> some View {
        Card(spacing: 0) {
            sectionTitle("Ziele")
            NumberField(label: "Schlafziel", unit: "h",
                        value: Binding(get: { store.profile.sleepGoalHours },
                                       set: { value in if let value { store.update { $0.sleepGoalHours = value } } }),
                        range: Profile.sleepGoalRange, fractionDigits: 1, optional: false, showsSeparator: false)
            NumberField(label: "Bewegung pro Woche", unit: "min",
                        value: Binding(get: { Double(store.profile.weeklyActivityGoalMinutes) },
                                       set: { value in
                                           if let value { store.update { $0.weeklyActivityGoalMinutes = Int(value) } }
                                       }),
                        range: Double(Profile.weeklyActivityGoalRange.lowerBound)...Double(Profile.weeklyActivityGoalRange.upperBound),
                        optional: false)
            SettingsRow(label: "Maximalpuls selbst festlegen", detail: "zum Beispiel aus einem Belastungstest") {
                ThemedToggle(label: "Maximalpuls selbst festlegen", isOn: Binding(
                    get: { store.profile.maxHeartRateOverride != nil },
                    set: { on in
                        store.update { profile in
                            if on {
                                let fromAge = profile.age(inYear: year).map(ProfileEstimates.maxHeartRate(age:)) ?? 190
                                profile.maxHeartRateOverride = Int(fromAge.rounded())
                            } else {
                                profile.maxHeartRateOverride = nil
                            }
                        }
                    }
                ))
            }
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
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.label)
            .foregroundStyle(Theme.secondary)
            .padding(.bottom, 6)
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
