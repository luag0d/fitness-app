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
