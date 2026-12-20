import Foundation
import Testing
@testable import BandKit

@Suite("Profil und abgeleitete Werte")
struct ProfileTests {
    let year = 2026
    let man = Profile(sex: .male, birthYear: 1992, heightCm: 178, weightKg: 76)

    @Test("Alter aus dem Geburtsjahr")
    func age() {
        #expect(man.age(inYear: year) == 34)
        #expect(Profile().age(inYear: year) == nil)
    }

    @Test("Maximalpuls nach Tanaka, eigener Wert hat Vorrang")
    func maxHeartRate() {
        #expect(abs(ProfileEstimates.maxHeartRate(age: 34) - 184.2) < 1e-9)
        #expect(abs((ProfileEstimates.effectiveMaxHeartRate(profile: man, year: year) ?? 0) - 184.2) < 1e-9)
        var own = man
        own.maxHeartRateOverride = 192
        #expect(ProfileEstimates.effectiveMaxHeartRate(profile: own, year: year) == 192)
        #expect(ProfileEstimates.effectiveMaxHeartRate(profile: Profile(), year: year) == nil)
    }

    @Test("Startwert für den eigenen Maximalpuls")
    func suggestedOverride() {
        #expect(ProfileEstimates.suggestedMaxHeartRateOverride(profile: man, year: year) == 184)
        #expect(ProfileEstimates.suggestedMaxHeartRateOverride(profile: Profile(), year: year) == 180)
    }

    @Test("Grenze der moderaten Bewegung über die Pulsreserve")
    func reserve() {
        let threshold = ProfileEstimates.reserveThreshold(fraction: 0.4, resting: 54, max: 184.2)
        #expect(abs(threshold - 106.08) < 1e-9)
        #expect(abs((ProfileEstimates.reserveFraction(heartRate: threshold, resting: 54, max: 184.2) ?? 0) - 0.4) < 1e-9)
        #expect(ProfileEstimates.reserveFraction(heartRate: 80, resting: 60, max: 60) == nil)
    }

    @Test("Grundumsatz nach Mifflin, ohne Angabe das Mittel")
    func basalMetabolicRate() throws {
        #expect(try #require(ProfileEstimates.basalMetabolicRate(profile: man, year: year)) == 1707.5)
        var woman = man
        woman.sex = .female
        #expect(try #require(ProfileEstimates.basalMetabolicRate(profile: woman, year: year)) == 1541.5)
        var unspecified = man
        unspecified.sex = .unspecified
        #expect(try #require(ProfileEstimates.basalMetabolicRate(profile: unspecified, year: year)) == 1624.5)
    }

    @Test("Ohne Gewicht, Größe oder Alter kein Grundumsatz")
    func basalMetabolicRateNeedsEntries() {
        var profile = man
        profile.weightKg = nil
        #expect(ProfileEstimates.basalMetabolicRate(profile: profile, year: year) == nil)
        profile = man
        profile.heightCm = nil
        #expect(ProfileEstimates.basalMetabolicRate(profile: profile, year: year) == nil)
        profile = man
        profile.birthYear = nil
        #expect(ProfileEstimates.basalMetabolicRate(profile: profile, year: year) == nil)
    }

    @Test("TRIMP-Gewicht nach Banister")
    func trimp() {
        let male = ProfileEstimates.trimpWeight(fraction: 0.5, sex: .male)
        let female = ProfileEstimates.trimpWeight(fraction: 0.5, sex: .female)
        #expect(abs(male - 0.5 * 0.64 * exp(0.96)) < 1e-12)
        #expect(abs(female - 0.5 * 0.86 * exp(0.835)) < 1e-12)
        #expect(abs(ProfileEstimates.trimpWeight(fraction: 0.5, sex: .unspecified) - (male + female) / 2) < 1e-12)
        #expect(ProfileEstimates.trimpWeight(fraction: 0, sex: .male) == 0)
    }

    @Test("Werte werden auf sinnvolle Bereiche begrenzt")
    func clamping() {
        let wild = Profile(sex: .female, birthYear: 2024, heightCm: 20, weightKg: 400,
                           sleepGoalHours: 7.3, weeklyActivityGoalMinutes: 1234, maxHeartRateOverride: 90)
        let clamped = wild.clamped(year: year)
        #expect(clamped.age(inYear: year) == 10)
        #expect(clamped.heightCm == 100)
        #expect(clamped.weightKg == 250)
        #expect(clamped.sleepGoalHours == 7.5)
        #expect(clamped.weeklyActivityGoalMinutes == 600)
        #expect(clamped.maxHeartRateOverride == 120)
        #expect(Profile(birthYear: 1900).clamped(year: year).age(inYear: year) == 100)
        #expect(man.clamped(year: year) == man)
    }

    @Test("Kodieren und Dekodieren, fehlende Schlüssel bekommen Standardwerte")
    func coding() throws {
        var own = man
        own.maxHeartRateOverride = 190
        own.sleepGoalHours = 6
        own.weeklyActivityGoalMinutes = 50
        let data = try JSONEncoder().encode(own)
        let decoded = try JSONDecoder().decode(Profile.self, from: data)
        #expect(decoded == own)
        // Own goals survive saving and the limits applied on every change.
        #expect(decoded.clamped(year: 2026).sleepGoalHours == 6)
        #expect(decoded.clamped(year: 2026).weeklyActivityGoalMinutes == 50)

        let old = try JSONDecoder().decode(Profile.self, from: Data(#"{"birthYear": 1980}"#.utf8))
        #expect(old.birthYear == 1980)
        #expect(old.sex == .unspecified)
        #expect(old.sleepGoalHours == 8)
        #expect(old.weeklyActivityGoalMinutes == 150)
        #expect(old.maxHeartRateOverride == nil)

        let unknown = try JSONDecoder().decode(Profile.self, from: Data(#"{"sex": "other", "heightCm": 170}"#.utf8))
        #expect(unknown.sex == .unspecified)
        #expect(unknown.heightCm == 170)
    }
}
