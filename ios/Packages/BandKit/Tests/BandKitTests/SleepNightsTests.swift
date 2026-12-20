import Foundation
import Testing
@testable import BandKit

@Suite("Nächte aus Lage und Puls")
struct SleepNightsTests {
    typealias Night = SleepDetectionTests

    /// One heart rate per second from 15:00 the day before to 15:00: awake alternating 66 and 80
    /// per minute, asleep from 23:00 to 07:00 between 48 and 52.
    static func heart() -> [HeartSample] {
        let asleep = UInt32(Night.at(-1, 23).timeIntervalSince1970)..<UInt32(Night.at(0, 7).timeIntervalSince1970)
        return (UInt32(Night.at(-1, 15).timeIntervalSince1970)..<UInt32(Night.at(0, 15).timeIntervalSince1970)).map { unix in
            let minute = unix / 60
            let rate = asleep.contains(unix) ? 48 + minute % 5 : (minute.isMultiple(of: 2) ? 66 : 80)
            return HeartSample(unix: unix, heartRate: UInt8(rate))
        }
    }

    func near(_ date: Date, _ expected: Date, minutes: Double = 5) -> Bool {
        abs(date.timeIntervalSince(expected)) <= minutes * 60
    }

    @Test("Eine Nacht aus Lage und Puls: Fenster und Pulsfenster passen, nicht unsicher")
    func evaluate() throws {
        let motion = Night.quietNight()
        let heart = Self.heart()
        let night = try #require(SleepNights.evaluate(motion: motion, heart: heart, morning: Night.morning,
                                                      calendar: Night.calendar))
        let pulse = try #require(night.pulseWindow)
        #expect(near(night.window.start, Night.at(-1, 23)))
        #expect(near(night.window.end, Night.at(0, 7)))
        #expect(near(pulse.start, Night.at(-1, 23)))
        #expect(near(pulse.end, Night.at(0, 7)))
        #expect(!night.uncertain)
        #expect(SleepNights.pulseWindow(heart: heart, morning: Night.morning, calendar: Night.calendar) == pulse)
        #expect(night == SleepDetection.night(motion: motion, morning: Night.morning, calendar: Night.calendar,
                                              pulseWindow: pulse))
    }

    @Test("Ohne Puls bleibt die Nacht, nur ohne Pulsfenster; die Achse wird durchgereicht")
    func withoutHeart() throws {
        let motion = Night.quietNight()
        let night = try #require(SleepNights.evaluate(motion: motion, heart: [], morning: Night.morning,
                                                      calendar: Night.calendar))
        #expect(night.pulseWindow == nil)
        #expect(!night.uncertain)
        #expect(SleepNights.evaluate(motion: motion, heart: [], morning: Night.morning, calendar: Night.calendar,
                                     perpendicular: .x)
                == SleepDetection.night(motion: motion, morning: Night.morning, calendar: Night.calendar,
                                        pulseWindow: nil, perpendicular: .x))
    }

    static func record(_ unix: UInt32, heartRate: UInt8, z: Float = 1, version: UInt8 = 24) throws -> HistoricalRecord {
        let frame = try Frame(parsing: RecordsTests.recordFrame(unix: unix, heartRate: heartRate, version: version,
                                                                motion: (0, 0, z)))
        return try #require(HistoricalRecord(frame))
    }

    @Test("Sekunden zusammentragen: zuletzt gelesener Wert gilt, nur Version 24, Puls 0 ohne Puls, Lage gerundet wie im Speicher")
    func recordSeconds() throws {
        var seconds = RecordSeconds()
        for record in [
            try Self.record(11, heartRate: 60, z: 1),
            try Self.record(12, heartRate: 0, z: 0.5),
            try Self.record(13, heartRate: 70, z: 0.5, version: 23),
            try Self.record(11, heartRate: 62, z: 0.75),
            try Self.record(14, heartRate: 61, z: 1),
            try Self.record(14, heartRate: 0, z: 0.25),
            try Self.record(10, heartRate: 59, z: 1),
            try Self.record(15, heartRate: 0, z: 0.123456),
        ] {
            seconds.add(record)
        }
        #expect(seconds.motionSamples() == [
            MotionSample(unix: 10, x: 0, y: 0, z: 1), MotionSample(unix: 11, x: 0, y: 0, z: 0.75),
            MotionSample(unix: 12, x: 0, y: 0, z: 0.5), MotionSample(unix: 14, x: 0, y: 0, z: 0.25),
            MotionSample(unix: 15, x: 0, y: 0, z: 0.1235),
        ])
        // Heart rate 0 is no value, so it does not replace the 61 read before, as in the store.
        #expect(seconds.heartSamples() == [
            HeartSample(unix: 10, heartRate: 59), HeartSample(unix: 11, heartRate: 62),
            HeartSample(unix: 14, heartRate: 61),
        ])
        #expect(seconds.otherVersions == 1)
        #expect(RecordSeconds().motionSamples().isEmpty)
    }
}
