import Foundation
import Testing
@testable import BandKit

@Suite("Tragezeit und Armwinkel")
struct WearTimeAndAngleTests {
    func flat(_ unix: UInt32) -> MotionSample { MotionSample(unix: unix, x: 0, y: 0, z: 1) }

    func close(_ value: Double?, _ expected: Double) -> Bool {
        guard let value else { return false }
        return abs(value - expected) < 1e-9
    }

    @Test("Lücken bis 60 s gelten als getragen, ab 61 s beginnt ein neuer Abschnitt")
    func wearGaps() {
        let first = (100...109).map(flat)
        let afterSixty = (170...179).map(flat)      // 60 s without data after second 109
        let afterSixtyOne = (241...249).map(flat)   // 61 s without data after second 179
        let segments = WearTime.segments(first + afterSixty + afterSixtyOne)
        #expect(segments == [WearTime.interval(100, 180), WearTime.interval(241, 250)])
        #expect(WearTime.segments(first + (169...179).map(flat)).count == 1)  // 59 s
        #expect(WearTime.segments([]).isEmpty)
    }

    @Test("Tragezeit ordnet die Eingabe und zählt doppelte Sekunden einmal")
    func wearUnordered() {
        let samples = [flat(5), flat(3), flat(4), flat(4)]
        #expect(WearTime.segments(samples) == [WearTime.interval(3, 6)])
    }

    @Test("Winkel aus bekannter Lage")
    func knownPositions() {
        func angle(_ x: Double, _ y: Double, _ z: Double, _ axis: ArmAngle.Axis = .z) -> Double? {
            ArmAngle.epochs([MotionSample(unix: 1_000, x: x, y: y, z: z)], perpendicular: axis).first?.angle
        }
        #expect(close(angle(0, 0, 1), 90))
        #expect(close(angle(0, 0, -1), -90))
        #expect(close(angle(1, 0, 0), 0))
        #expect(close(angle(0, 1, 0), 0))
        #expect(close(angle(0.5.squareRoot(), 0, 0.5.squareRoot()), 45))
        #expect(close(angle(1, 0, 0, .x), 90))
        #expect(close(angle(0, -1, 0, .y), -90))
        #expect(close(angle(0, 0, 0), 0))
    }

    @Test("Der Median über 5 Sekunden filtert einen einzelnen Ausreißer")
    func medianFiltersOutlier() {
        var samples = (0..<30).map { flat(1_000 + UInt32($0)) }
        samples[12] = MotionSample(unix: 1_012, x: 1, y: 0, z: -1)
        let epochs = ArmAngle.epochs(samples)
        #expect(epochs.count == 6)
        #expect(epochs.allSatisfy { close($0.angle, 90) })
    }

    @Test("Epochen beginnen bei Vielfachen von 5 und sind lückenlos, ohne Daten nil")
    func epochAlignment() {
        let samples = (1_003...1_006).map(flat) + [flat(1_021)]
        let epochs = ArmAngle.epochs(samples)
        #expect(epochs.map { Int($0.start.timeIntervalSince1970) } == [1_000, 1_005, 1_010, 1_015, 1_020])
        #expect(epochs.map { $0.angle != nil } == [true, true, false, false, true])
        #expect(ArmAngle.epochs([]).isEmpty)
    }

    @Test("Ein Epochenwert ist das Mittel der Sekundenwinkel")
    func epochMean() {
        // Seconds 0 to 2 lie flat, 3 and 4 vertical. The medians of seconds 0 to 2 see mostly flat
        // values (90°), second 3 two of each (0.5 g on both axes, 45°), second 4 mostly vertical
        // ones (0°). Mean (3 · 90 + 45 + 0) ÷ 5.
        let samples = (0...2).map { flat(1_000 + UInt32($0)) }
            + (3...4).map { MotionSample(unix: 1_000 + UInt32($0), x: 1, y: 0, z: 0) }
        let epochs = ArmAngle.epochs(samples)
        #expect(epochs.count == 1)
        #expect(close(epochs[0].angle, 63))
    }
}

/// Reproducible random numbers for generated series (SplitMix64).
struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        return value ^ (value >> 31)
    }
}

@Suite("Schlaf nach van Hees")
struct SleepDetectionTests {
    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return calendar
    }()

    /// 10.12.2026, the morning of waking up.
    static let morning = calendar.date(from: DateComponents(year: 2026, month: 12, day: 10))!

    /// Clock time on the day of `morning` (day 0) or the day before (day −1).
    static func at(_ day: Int, _ hour: Int, _ minute: Int = 0, morning: Date = morning) -> Date {
        let date = calendar.date(byAdding: .day, value: day, to: morning)!
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: date)!
    }

    enum Position {
        /// Lies at this arm angle in degrees, with a little noise.
        case still(Double)
        /// A new random position every second.
        case active
        /// Taken off: no data.
        case off
    }

    /// Samples at 1 Hz. Every part lasts until the next one starts, the last one until `end`.
    static func series(_ parts: [(Date, Position)], until end: Date, noise: Double = 0.003) -> [MotionSample] {
        var generator = SeededGenerator(state: 42)
        var samples: [MotionSample] = []
        for (index, part) in parts.enumerated() {
            let partEnd = index + 1 < parts.count ? parts[index + 1].0 : end
            for unix in UInt32(part.0.timeIntervalSince1970)..<UInt32(partEnd.timeIntervalSince1970) {
                switch part.1 {
                case .off:
                    continue
                case let .still(angle):
                    let radians = angle * .pi / 180
                    func jitter() -> Double { noise > 0 ? Double.random(in: -noise...noise, using: &generator) : 0 }
                    samples.append(MotionSample(unix: unix, x: cos(radians) + jitter(), y: jitter(),
                                                z: sin(radians) + jitter()))
                case .active:
                    let tilt = Double.random(in: -Double.pi / 2...Double.pi / 2, using: &generator)
                    let turn = Double.random(in: 0..<2 * Double.pi, using: &generator)
                    samples.append(MotionSample(unix: unix, x: cos(tilt) * cos(turn), y: cos(tilt) * sin(turn),
                                                z: sin(tilt)))
                }
            }
        }
        return samples
    }

    /// Active in the evening and morning, asleep from 23:00 to 07:00 with two turns.
    static func quietNight(_ extra: [(Date, Position)] = [], noise: Double = 0.003) -> [MotionSample] {
        let parts: [(Date, Position)] = [
            (at(-1, 20), .active), (at(-1, 23), .still(10)), (at(0, 2), .still(-30)),
            (at(0, 4, 30), .still(20)), (at(0, 7), .active),
        ] + extra
        return series(parts.sorted { $0.0 < $1.0 }, until: at(0, 9), noise: noise)
    }

    static let night = SleepDetection.night(motion: quietNight(), morning: morning, calendar: calendar,
                                            pulseWindow: nil)!

    func near(_ date: Date, _ expected: Date, minutes: Double = 5) -> Bool {
        abs(date.timeIntervalSince(expected)) <= minutes * 60
    }

    @Test("Ruhige Nacht: Fenster auf wenige Minuten genau, fast nur Schlaf")
    func quiet() {
        let night = Self.night
        #expect(near(night.window.start, Self.at(-1, 23)))
        #expect(near(night.window.end, Self.at(0, 7)))
        #expect(abs(night.sleepMinutes - 480) <= 10)
        #expect(night.sleepMinutes + night.wakeMinutes == Int((night.window.duration / 60).rounded()))
        #expect(night.awakenings == 0)
        #expect(night.gaps.isEmpty)
        #expect(night.efficiency > 97)
        #expect(!night.eveningDay)
        #expect(!night.uncertain)
        #expect(night.morning == Self.morning)
        #expect(night.threshold.applied >= 0.13)
        #expect(night.sleep.allSatisfy { night.window.start <= $0.start && $0.end <= night.window.end })
    }

    @Test("Eine Wachphase in der Nacht ergibt eine Aufwachphase")
    func wakePhase() {
        let samples = Self.quietNight([(Self.at(0, 3), .active), (Self.at(0, 3, 20), .still(-30))])
        let night = SleepDetection.night(motion: samples, morning: Self.morning, calendar: Self.calendar,
                                         pulseWindow: nil)!
        #expect(near(night.window.start, Self.at(-1, 23)))
        #expect(near(night.window.end, Self.at(0, 7)))
        #expect(night.awakenings == 1)
        #expect(abs(night.wakeMinutes - 20) <= 3)
        let awake = DateInterval(start: Self.at(0, 3), end: Self.at(0, 3, 20))
        #expect(night.sleep.allSatisfy { $0.end <= awake.start || $0.start >= awake.end })
    }

    @Test("Eine Lücke in der Nacht ist kein Schlaf und wird als Lücke mitgegeben")
    func gapInNight() {
        let samples = Self.quietNight([(Self.at(0, 3), .off), (Self.at(0, 3, 20), .still(-30))])
        let night = SleepDetection.night(motion: samples, morning: Self.morning, calendar: Self.calendar,
                                         pulseWindow: nil)!
        let gap = DateInterval(start: Self.at(0, 3), end: Self.at(0, 3, 20))
        #expect(night.gaps == [gap])
        #expect(near(night.window.start, Self.at(-1, 23)))
        #expect(near(night.window.end, Self.at(0, 7)))
        #expect(night.sleep.allSatisfy { $0.end <= gap.start || $0.start >= gap.end })
        #expect(abs(night.sleepMinutes - 460) <= 10)
    }

    @Test("Aussetzer bis 60 s in der Nacht unterbrechen weder Fenster noch Schlaf")
    func shortDropouts() throws {
        let from = UInt32(Self.at(-1, 23).timeIntervalSince1970), to = UInt32(Self.at(0, 7).timeIntervalSince1970)
        // 10 s without data every 10 minutes, and once 60 s.
        let samples = Self.quietNight().filter { sample in
            guard sample.unix >= from, sample.unix < to else { return true }
            let offset = sample.unix - from
            return offset % 600 >= 10 && !(10_900..<10_960).contains(offset)
        }
        let night = try #require(SleepDetection.night(motion: samples, morning: Self.morning,
                                                      calendar: Self.calendar, pulseWindow: nil))
        #expect(near(night.window.start, Self.at(-1, 23)))
        #expect(near(night.window.end, Self.at(0, 7)))
        #expect(abs(night.sleepMinutes - 480) <= 10)
        #expect(night.awakenings == 0)
        #expect(night.gaps.isEmpty)
    }

    @Test("Ein unruhiger Tag ohne Schlaf ergibt keine Nacht, auch wenn die Schwelle mitwächst")
    func restlessDay() {
        let active = Self.series([(Self.at(-1, 12), .active)], until: Self.at(0, 18))
        #expect(SleepDetection.night(motion: active, morning: Self.morning, calendar: Self.calendar,
                                     pulseWindow: nil) == nil)
        // Band off for the night, e.g. while charging.
        let charging = Self.series([(Self.at(-1, 12), .active), (Self.at(-1, 22), .off), (Self.at(0, 7), .active)],
                                   until: Self.at(0, 18))
        #expect(SleepDetection.night(motion: charging, morning: Self.morning, calendar: Self.calendar,
                                     pulseWindow: nil) == nil)
    }

    @Test("Blöcke bis 30 min fallen weg, Lücken unter 60 min werden überbrückt")
    func blocks() {
        // In epochs of 5 s: 12 per minute.
        func quiet(_ minutes: Int) -> [Bool] { Array(repeating: true, count: minutes * 12) }
        func busy(_ minutes: Int) -> [Bool] { Array(repeating: false, count: minutes * 12) }
        // A (35) and B (35) are 59 min apart and become 129 min. D (100) alone would be shorter,
        // with C (30, too short) 10 min after it, it would be longer.
        let pattern = quiet(35) + busy(59) + quiet(35) + busy(60) + quiet(100) + busy(10) + quiet(30) + busy(5)
        #expect(SleepDetection.longestBlock(pattern) == 0..<(129 * 12))
        #expect(SleepDetection.longestBlock(quiet(30)) == nil)
        #expect(SleepDetection.longestBlock(quiet(30) + [true]) == 0..<(30 * 12 + 1))
        // A gap of exactly 60 min is not bridged: two blocks of 31 min, the first one wins.
        #expect(SleepDetection.longestBlock(quiet(31) + busy(60) + quiet(31)) == 0..<(31 * 12))
    }

    @Test("Schlaf braucht 5 min ohne Winkeländerung über 5°, Epochen ohne Daten unterbrechen")
    func sleepRuns() {
        let still = [Double?](repeating: 10, count: 60)
        #expect(SleepDetection.sleepRuns(still) == [0..<60])
        #expect(SleepDetection.sleepRuns(Array(still.dropLast())).isEmpty)
        // Steps of exactly 5° keep the run, a step of 5.1° ends it.
        let creeping = (0..<60).map { Double?(Double($0) * 5) }
        #expect(SleepDetection.sleepRuns(creeping) == [0..<60])
        #expect(SleepDetection.sleepRuns(still + [15.1] + still) == [0..<60, 61..<121])
        #expect(SleepDetection.sleepRuns(still + [nil] + still) == [0..<60, 61..<121])
    }

    @Test("Schwelle unter 0,13° wird angehoben, über 0,50° nur in der begrenzten Fassung gekappt")
    func thresholdBounds() {
        let night = SleepDetection.night(motion: Self.quietNight(noise: 0), morning: Self.morning,
                                         calendar: Self.calendar, pulseWindow: nil)!
        #expect(night.threshold == SleepNight.Threshold(raw: 0, bounded: 0.13, applied: 0.13))
        #expect(near(night.window.start, Self.at(-1, 23)))
        #expect(near(night.window.end, Self.at(0, 7)))

        let high = SleepDetection.threshold(percentile: 0.04)
        #expect(abs(high.raw - 0.6) < 1e-12)
        #expect(high.bounded == 0.5)
        #expect(high.applied == high.raw)
        let middle = SleepDetection.threshold(percentile: 0.02)
        #expect(middle.bounded == middle.raw && middle.applied == middle.raw)
    }

    @Test("Endet das Fenster zwischen 11 und 12 Uhr, gilt der Tag von 18 bis 18 Uhr")
    func eveningDay() {
        func lateNight(until hour: Int, _ minute: Int) -> SleepNight? {
            let samples = Self.series([(Self.at(-1, 20), .active), (Self.at(0, 3), .still(10)),
                                       (Self.at(0, hour, minute), .active)], until: Self.at(0, 14))
            return SleepDetection.night(motion: samples, morning: Self.morning, calendar: Self.calendar,
                                        pulseWindow: nil)
        }
        let late = lateNight(until: 11, 30)!
        #expect(late.eveningDay)
        #expect(near(late.window.start, Self.at(0, 3)))
        #expect(near(late.window.end, Self.at(0, 11, 30)))
        // Asleep past noon: the day from 12 to 12 cuts the window at 12:00, the evening day does not.
        let pastNoon = lateNight(until: 12, 40)!
        #expect(pastNoon.eveningDay)
        #expect(near(pastNoon.window.end, Self.at(0, 12, 40)))
    }

    @Test("Nacht mit Zeitumstellung: Tag aus dem Kalender, Fenster mit 9 Stunden")
    func daylightSaving() {
        let autumn = Self.calendar.date(from: DateComponents(year: 2026, month: 10, day: 25))!
        let spring = Self.calendar.date(from: DateComponents(year: 2026, month: 3, day: 29))!
        #expect(SleepDetection.day(morning: autumn, hour: 12, calendar: Self.calendar)?.duration == TimeInterval(25 * 3_600))
        #expect(SleepDetection.day(morning: spring, hour: 12, calendar: Self.calendar)?.duration == TimeInterval(23 * 3_600))
        #expect(SleepDetection.day(morning: autumn, hour: 12, calendar: Self.calendar)?.end
                == Self.at(0, 12, morning: autumn))

        // 23:00 summer time to 07:00 winter time.
        let samples = Self.series([(Self.at(-1, 20, morning: autumn), .active),
                                   (Self.at(-1, 23, morning: autumn), .still(10)),
                                   (Self.at(0, 7, morning: autumn), .active)],
                                  until: Self.at(0, 9, morning: autumn))
        let night = SleepDetection.night(motion: samples, morning: autumn, calendar: Self.calendar, pulseWindow: nil)!
        #expect(night.morning == autumn)
        #expect(near(night.window.start, Self.at(-1, 23, morning: autumn)))
        #expect(near(night.window.end, Self.at(0, 7, morning: autumn)))
        #expect(abs(night.sleepMinutes - 540) <= 10)
    }

    @Test("Unsicher erst, wenn der Puls um mehr als 60 min abweicht")
    func uncertain() {
        let window = DateInterval(start: Self.at(-1, 23), end: Self.at(0, 7))
        func shifted(start: TimeInterval = 0, end: TimeInterval = 0) -> DateInterval {
            DateInterval(start: window.start.addingTimeInterval(start), end: window.end.addingTimeInterval(end))
        }
        #expect(!SleepDetection.isUncertain(window, pulseWindow: nil))
        #expect(!SleepDetection.isUncertain(window, pulseWindow: shifted(start: 3_600, end: -3_600)))
        #expect(!SleepDetection.isUncertain(window, pulseWindow: shifted(start: -3_600, end: 3_600)))
        #expect(SleepDetection.isUncertain(window, pulseWindow: shifted(start: 3_601)))
        #expect(SleepDetection.isUncertain(window, pulseWindow: shifted(end: -3_601)))

        let pulse = DateInterval(start: Self.at(0, 1), end: Self.at(0, 7))
        let night = SleepDetection.night(motion: Self.quietNight(), morning: Self.morning, calendar: Self.calendar,
                                         pulseWindow: pulse)!
        #expect(night.uncertain)
        #expect(night.pulseWindow == pulse)
    }

    @Test("Ohne Block über 30 min keine Nacht")
    func noWindow() {
        #expect(SleepDetection.night(motion: [], morning: Self.morning, calendar: Self.calendar, pulseWindow: nil) == nil)
        let short = Self.series([(Self.at(0, 2), .still(10))], until: Self.at(0, 2, 30))
        #expect(SleepDetection.night(motion: short, morning: Self.morning, calendar: Self.calendar,
                                     pulseWindow: nil) == nil)
    }

    @Test("Codable hin und zurück")
    func codable() throws {
        let data = try JSONEncoder().encode(Self.night)
        #expect(try JSONDecoder().decode(SleepNight.self, from: data) == Self.night)
        #expect(SleepNight.algorithmVersion == 1)
    }
}
