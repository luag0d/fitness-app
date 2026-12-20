import Foundation
import Testing
@testable import BandKit

@Suite("Datensätze aus Rohdaten")
struct RecordsTests {
    static func recordFrame(unix: UInt32, heartRate: UInt8, rr: [UInt16] = [], version: UInt8 = 24,
                            motion: (Float, Float, Float) = (0, 0, 0), payloadSize: Int = 93) -> [UInt8] {
        // Payload index = frame offset − 7.
        var payload = [UInt8](repeating: 0, count: 93)
        payload.replaceSubrange(4..<8, with: Bytes.le(unix))
        payload[14] = heartRate
        payload[15] = UInt8(rr.count)
        for (index, interval) in rr.enumerated() {
            payload[16 + 2 * index] = UInt8(interval & 0xFF)
            payload[17 + 2 * index] = UInt8(interval >> 8)
        }
        for (index, value) in [motion.0, motion.1, motion.2].enumerated() {
            payload.replaceSubrange(33 + 4 * index ..< 37 + 4 * index, with: Bytes.le(value.bitPattern))
        }
        return Frame.build(type: PacketType.historicalData.rawValue, seq: version, cmd: 0,
                           payload: Array(payload.prefix(payloadSize)))
    }

    static func stored(_ id: Int64, _ bytes: [UInt8], session: String = "s1",
                       characteristic: Characteristic = .data) -> StoredNotification {
        StoredNotification(id: id, notification: RawNotification(
            sessionID: session, characteristic: characteristic,
            receivedAt: Date(timeIntervalSince1970: 1_796_900_000), block: 1, bytes: bytes))
    }

    @Test("Zeit, Puls und RR-Intervalle werden gelesen")
    func fields() throws {
        let frame = try Frame(parsing: Self.recordFrame(unix: 1_796_900_000, heartRate: 58, rr: [1020, 998, 1043]))
        let record = try #require(HistoricalRecord(frame))
        #expect(record.unix == 1_796_900_000)
        #expect(record.heartRate == 58)
        #expect(record.version == 24)
        #expect(record.rrIntervals == [1020, 998, 1043])
        #expect(record.bytes == frame.bytes)
    }

    @Test("Ohne RR-Intervalle bleibt die Liste leer, eine zu große Anzahl endet vor der Prüfsumme")
    func rrBounds() throws {
        let none = try Frame(parsing: Self.recordFrame(unix: 1, heartRate: 60))
        #expect(HistoricalRecord(none)?.rrIntervals == [])
        var payload = [UInt8](repeating: 0, count: 20)
        payload[15] = 200
        let short = try Frame(parsing: Frame.build(type: PacketType.historicalData.rawValue, seq: 24, cmd: 0, payload: payload))
        // Frame of 31 bytes: intervals at 23, 25 fit before the CRC at 27.
        #expect(HistoricalRecord(short)?.rrIntervals.count == 2)
    }

    @Test("Die Lage wird in Version 24 gelesen")
    func motion() throws {
        let frame = try Frame(parsing: Self.recordFrame(unix: 1_796_900_000, heartRate: 0, motion: (0.25, -0.5, 1.03)))
        let record = try #require(HistoricalRecord(frame))
        #expect(record.motion == MotionSample(unix: 1_796_900_000, x: 0.25, y: -0.5, z: Double(Float(1.03))))
    }

    @Test("Andere Versionen haben keine Lage")
    func motionOtherVersion() throws {
        let frame = try Frame(parsing: Self.recordFrame(unix: 1, heartRate: 60, version: 25, motion: (0, 0, 1)))
        #expect(try #require(HistoricalRecord(frame)).motion == nil)
    }

    @Test("Ein Frame, der vor dem Ende der Lage aufhört, hat keine Lage")
    func motionShortFrame() throws {
        // Payload of 45 bytes: z ends at frame offset 52, right before the CRC.
        let fits = try Frame(parsing: Self.recordFrame(unix: 1, heartRate: 60, motion: (0, 0, 1), payloadSize: 45))
        #expect(HistoricalRecord(fits)?.motion == MotionSample(unix: 1, x: 0, y: 0, z: 1))
        let short = try Frame(parsing: Self.recordFrame(unix: 1, heartRate: 60, motion: (0, 0, 1), payloadSize: 44))
        #expect(try #require(HistoricalRecord(short)).motion == nil)
    }

    @Test("Nicht endliche Werte und Beträge über 16 g ergeben keine Lage")
    func motionInvalid() throws {
        let invalid: [(Float, Float, Float)] = [
            (.nan, 0, 1), (0, .infinity, 1), (0, 0, -.infinity), (16.5, 0, 0), (0, 0, -16.5),
        ]
        for motion in invalid {
            let frame = try Frame(parsing: Self.recordFrame(unix: 1, heartRate: 60, motion: motion))
            #expect(try #require(HistoricalRecord(frame)).motion == nil)
        }
        let limit = try Frame(parsing: Self.recordFrame(unix: 1, heartRate: 60, motion: (16, -16, 0)))
        #expect(HistoricalRecord(limit)?.motion == MotionSample(unix: 1, x: 16, y: -16, z: 0))
    }

    @Test("Andere Pakettypen sind keine Datensätze")
    func otherTypes() throws {
        let frame = try Frame(parsing: Frame.build(type: PacketType.metadata.rawValue, seq: 0, cmd: 1, payload: [UInt8](repeating: 0, count: 30)))
        #expect(HistoricalRecord(frame) == nil)
    }

    @Test("Fragmente über mehrere Benachrichtigungen, Fortsetzung erst nach einem vollständigen Frame")
    func fragments() {
        let first = Self.recordFrame(unix: 100, heartRate: 60)
        let second = Self.recordFrame(unix: 101, heartRate: 61)
        var reader = RecordReader()
        #expect(reader.push(Self.stored(1, Array(first[0..<50]))).isEmpty)
        #expect(reader.resumeAfter == 0)
        let done = reader.push(Self.stored(2, Array(first[50...]) + Array(second[0..<10])))
        #expect(done.map(\.unix) == [100])
        #expect(reader.resumeAfter == 0)
        #expect(reader.push(Self.stored(3, Array(second[10...]))).map(\.unix) == [101])
        #expect(reader.resumeAfter == 3)
    }

    @Test("Andere Charakteristiken werden übergangen, rücken die Fortsetzung aber vor")
    func otherCharacteristics() {
        var reader = RecordReader()
        #expect(reader.push(Self.stored(1, Self.recordFrame(unix: 5, heartRate: 50), characteristic: .event)).isEmpty)
        #expect(reader.resumeAfter == 1)
    }

    @Test("Ein Sitzungswechsel verwirft den halben Frame der alten Sitzung")
    func sessionChange() {
        let frame = Self.recordFrame(unix: 200, heartRate: 70)
        var reader = RecordReader()
        _ = reader.push(Self.stored(1, Array(frame[0..<40]), session: "a"))
        let records = reader.push(Self.stored(2, frame, session: "b"))
        #expect(records.map(\.unix) == [200])
        #expect(reader.resumeAfter == 2)
        let stats = reader.finish()
        #expect(stats.frames == 1)
        #expect(stats.droppedBytes == 40)
    }
}
