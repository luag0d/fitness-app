import Foundation
import Testing
@testable import BandKit

@Suite("Datensätze aus Rohdaten")
struct RecordsTests {
    static func recordFrame(unix: UInt32, heartRate: UInt8, rr: [UInt16] = [], version: UInt8 = 24) -> [UInt8] {
        // Payload index = frame offset − 7.
        var payload = [UInt8](repeating: 0, count: 93)
        payload.replaceSubrange(4..<8, with: Bytes.le(unix))
        payload[14] = heartRate
        payload[15] = UInt8(rr.count)
        for (index, interval) in rr.enumerated() {
            payload[16 + 2 * index] = UInt8(interval & 0xFF)
            payload[17 + 2 * index] = UInt8(interval >> 8)
        }
        return Frame.build(type: PacketType.historicalData.rawValue, seq: version, cmd: 0, payload: payload)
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
