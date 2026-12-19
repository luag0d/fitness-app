import Foundation

/// Sex as entered in the settings. `.unspecified` ("keine Angabe") is also the value
/// before anything was entered.
public enum Sex: String, Codable, Sendable, CaseIterable {
    case female
    case male
    case unspecified
}

/// What the user enters about themselves and their goals. Everything about the body is
/// optional; values that need a missing entry are simply not calculated.
///
/// The age is stored as birth year, so it does not have to be updated every year. It is
/// derived as calendar year minus birth year, which is at most one year off; for the
/// formulas below that is far below their own error.
public struct Profile: Codable, Equatable, Sendable {
    public var sex: Sex
    public var birthYear: Int?
    public var heightCm: Double?
    public var weightKg: Double?
    public var sleepGoalHours: Double
    public var weeklyActivityGoalMinutes: Int
    /// Set by hand in the settings; replaces the maximum heart rate from the age.
    public var maxHeartRateOverride: Int?

    public static let ageRange = 10...100
    public static let heightRange = 100.0...230.0
    public static let weightRange = 30.0...250.0
    public static let sleepGoalRange = 5.0...12.0
    public static let sleepGoalStep = 0.5
    public static let weeklyActivityGoalRange = 30...600
    public static let weeklyActivityGoalStep = 10
    public static let maxHeartRateRange = 120...230

    public init(sex: Sex = .unspecified, birthYear: Int? = nil, heightCm: Double? = nil, weightKg: Double? = nil,
                sleepGoalHours: Double = 8, weeklyActivityGoalMinutes: Int = 150, maxHeartRateOverride: Int? = nil) {
        self.sex = sex
        self.birthYear = birthYear
        self.heightCm = heightCm
        self.weightKg = weightKg
        self.sleepGoalHours = sleepGoalHours
        self.weeklyActivityGoalMinutes = weeklyActivityGoalMinutes
        self.maxHeartRateOverride = maxHeartRateOverride
    }

    /// Missing keys get their defaults, so files written by older versions still load.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = Profile()
        // An unknown value (e.g. from a newer version) must not make the whole file unreadable.
        sex = (try? container.decodeIfPresent(Sex.self, forKey: .sex)) ?? defaults.sex
        birthYear = try container.decodeIfPresent(Int.self, forKey: .birthYear)
        heightCm = try container.decodeIfPresent(Double.self, forKey: .heightCm)
        weightKg = try container.decodeIfPresent(Double.self, forKey: .weightKg)
        sleepGoalHours = try container.decodeIfPresent(Double.self, forKey: .sleepGoalHours) ?? defaults.sleepGoalHours
        weeklyActivityGoalMinutes = try container.decodeIfPresent(Int.self, forKey: .weeklyActivityGoalMinutes)
            ?? defaults.weeklyActivityGoalMinutes
        maxHeartRateOverride = try container.decodeIfPresent(Int.self, forKey: .maxHeartRateOverride)
    }

    /// Age in full calendar years, nil without birth year.
    public func age(inYear year: Int) -> Int? {
        birthYear.map { year - $0 }
    }

    /// All values limited to sensible ranges; goals rounded to their steps.
    public func clamped(year: Int) -> Profile {
        var result = self
        if let birthYear {
            result.birthYear = min(max(birthYear, year - Self.ageRange.upperBound), year - Self.ageRange.lowerBound)
        }
        result.heightCm = heightCm.map { $0.clamped(to: Self.heightRange) }
        result.weightKg = weightKg.map { $0.clamped(to: Self.weightRange) }
        let steps = (sleepGoalHours / Self.sleepGoalStep).rounded() * Self.sleepGoalStep
        result.sleepGoalHours = steps.clamped(to: Self.sleepGoalRange)
        let minutes = Int((Double(weeklyActivityGoalMinutes) / Double(Self.weeklyActivityGoalStep)).rounded())
            * Self.weeklyActivityGoalStep
        result.weeklyActivityGoalMinutes = minutes.clamped(to: Self.weeklyActivityGoalRange)
        result.maxHeartRateOverride = maxHeartRateOverride.map { $0.clamped(to: Self.maxHeartRateRange) }
        return result
    }
}

/// Values derived from the profile, following docs/berechnungsgrundlagen.md. All are own
/// approximations, not medical readings. Without the needed entries the result is nil.
public enum ProfileEstimates {
    /// Start of the moderate zone: 40 % of the heart rate reserve (section 5.1, 5.2).
    public static let moderateFraction = 0.4
    /// Start of the vigorous zone: 60 % of the heart rate reserve (section 5.1).
    public static let vigorousFraction = 0.6
    /// Resting heart rate assumed until the app measures one (own choice, documented in
    /// the section "Profilangaben").
    public static let assumedRestingHeartRate = 60.0

    /// Tanaka 2001: 208 − 0.7 × age, the same for women and men (section 5.1).
    public static func maxHeartRate(age: Int) -> Double {
        208 - 0.7 * Double(age)
    }

    /// Age used for the starting value of an own maximum heart rate without birth year.
    public static let fallbackAge = 40

    /// Starting value when the own maximum heart rate is switched on: the value from the
    /// age, without birth year the value for 40 years (180), to be adjusted by hand.
    public static func suggestedMaxHeartRateOverride(profile: Profile, year: Int) -> Int {
        Int(maxHeartRate(age: profile.age(inYear: year) ?? fallbackAge).rounded())
    }

    /// The value set by hand if there is one, otherwise the value from the age.
    public static func effectiveMaxHeartRate(profile: Profile, year: Int) -> Double? {
        if let override = profile.maxHeartRateOverride { return Double(override) }
        return profile.age(inYear: year).map(maxHeartRate(age:))
    }

    /// Heart rate at a fraction of the heart rate reserve (Karvonen, section 5.1).
    public static func reserveThreshold(fraction: Double, resting: Double, max: Double) -> Double {
        resting + fraction * (max - resting)
    }

    /// Fraction of the heart rate reserve for a heart rate, not limited to 0...1.
    public static func reserveFraction(heartRate: Double, resting: Double, max: Double) -> Double? {
        guard max > resting else { return nil }
        return (heartRate - resting) / (max - resting)
    }

    /// Basal metabolic rate in kcal per day after Mifflin 1990 (section 8.2). Without a
    /// sex the mean of the results for women and men (own choice).
    public static func basalMetabolicRate(profile: Profile, year: Int) -> Double? {
        guard let weight = profile.weightKg, let height = profile.heightCm,
              let age = profile.age(inYear: year) else { return nil }
        let base = 10 * weight + 6.25 * height - 5 * Double(age)
        return base + mifflinOffset(profile.sex)
    }

    /// Banister's TRIMP weight for one minute at a fraction of the heart rate reserve
    /// (section 5.3). Without a sex the mean of the results for women and men.
    public static func trimpWeight(fraction: Double, sex: Sex) -> Double {
        switch sex {
        case .male: fraction * 0.64 * exp(1.92 * fraction)
        case .female: fraction * 0.86 * exp(1.67 * fraction)
        case .unspecified: (trimpWeight(fraction: fraction, sex: .male) + trimpWeight(fraction: fraction, sex: .female)) / 2
        }
    }

    private static func mifflinOffset(_ sex: Sex) -> Double {
        switch sex {
        case .male: 5
        case .female: -161
        case .unspecified: (5 - 161) / 2
        }
    }
}

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
