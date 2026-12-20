import Foundation
import Testing
@testable import BandKit

private func temporaryURL(_ suffix: String) -> URL {
    FileManager.default.temporaryDirectory.appendingPathComponent("bandkit-\(UUID().uuidString)\(suffix)")
}

private func decompress(_ url: URL) throws -> [UInt8] {
    var all: [UInt8] = []
    try Gzip.forEachChunk(of: url) { all += $0 }
    return all
}

private func lines(_ url: URL) throws -> [[String: Any]] {
    try String(decoding: decompress(url), as: UTF8.self)
        .split(separator: "\n")
        .map { try JSONSerialization.jsonObject(with: Data($0.utf8)) as! [String: Any] }
}

@Suite("gzip")
struct GzipTests {
    @Test("Komprimieren und Entpacken ergibt dieselben Bytes, auch über mehrere Puffer")
    func roundTrip() throws {
        let url = temporaryURL(".gz")
        defer { try? FileManager.default.removeItem(at: url) }
        var generator = SystemRandomNumberGenerator()
        let noise = (0..<300_000).map { _ in UInt8.random(in: 0...255, using: &generator) }
        let text = Array(String(repeating: "Ruhepuls 52, HRV 61\n", count: 40_000).utf8)
        let writer = try GzipFileWriter(url: url)
        try writer.write(noise)
        try writer.write([])
        try writer.write(text)
        try writer.finish()
        let raw = try [UInt8](Data(contentsOf: url))
        #expect(raw.prefix(2) == [0x1F, 0x8B])
        #expect(try decompress(url) == noise + text)
    }

    @Test("Eine abgeschnittene Datei fällt auf")
    func truncated() throws {
        let url = temporaryURL(".gz")
        defer { try? FileManager.default.removeItem(at: url) }
        let writer = try GzipFileWriter(url: url)
        try writer.write(Array(String(repeating: "abc", count: 10_000).utf8))
        try writer.finish()
        let data = try Data(contentsOf: url)
        try data.prefix(data.count - 10).write(to: url)
        #expect(throws: GzipError.self) { try decompress(url) }
    }
}

@Suite("Export")
struct ExporterTests {
    private static func notification(_ index: Int) -> RawNotification {
        let length = index % 9 + 1
        var bytes: [UInt8] = []
        for offset in 0..<length {
            bytes.append(UInt8(truncatingIfNeeded: 0xF0 + offset * 7 + index))
        }
        let block: Int? = index < 20 ? index / 5 : nil
        return RawNotification(
            sessionID: "2026-12-09T10:00:00.000Z",
            characteristic: index % 3 == 0 ? .cmd : .data,
            receivedAt: Date(timeIntervalSince1970: 1_765_000_000.123 + Double(index)),
            block: block,
            bytes: bytes
        )
    }

    private func filledStore() async throws -> (SQLiteStore, [RawNotification]) {
        let store = try SQLiteStore(path: temporaryURL(".sqlite").path)
        let notifications = (0..<23).map(Self.notification)
        try await store.append(notifications)
        let (session, _, _) = makeSession(blocks: [])
        try await store.saveSession(await session.report())
        return (store, notifications)
    }

    @Test("Ein Export lässt sich wieder als gespeicherte Pakete lesen")
    func readBack() async throws {
        let (store, notifications) = try await filledStore()
        let url = temporaryURL(".ndjson.gz")
        defer { try? FileManager.default.removeItem(at: url) }
        _ = try await Exporter.write(store: store, to: url, appVersion: "0.6.0", now: Date(), batchSize: 5)
        var read: [StoredNotification] = []
        try Exporter.forEachNotification(in: url) { read.append($0) }
        #expect(read.map(\.id) == Array(1...23))
        for (stored, original) in zip(read, notifications) {
            #expect(stored.notification.sessionID == original.sessionID)
            #expect(stored.notification.characteristic == original.characteristic)
            #expect(stored.notification.block == original.block)
            #expect(stored.notification.bytes == original.bytes)
            #expect(SQLiteStore.millis(stored.notification.receivedAt) == SQLiteStore.millis(original.receivedAt))
        }
    }

    @Test("Datensätze aus einem Export, je Sitzung zusammengesetzt, ein halber Frame am Ende fällt weg")
    func readRecords() async throws {
        let store = try SQLiteStore(path: temporaryURL(".sqlite").path)
        let first = DeriveTests.notifications(unix: Array(1_000..<1_010)) { _ in 60 }.dropLast()
        let second = DeriveTests.notifications(unix: Array(2_000..<2_005), heartRate: { _ in 61 }, session: "s2")
        try await store.append(Array(first) + second)
        let url = temporaryURL(".ndjson.gz")
        defer { try? FileManager.default.removeItem(at: url) }
        _ = try await Exporter.write(store: store, to: url, appVersion: "0.8.0")
        var unix: [UInt32] = []
        let stats = try Exporter.forEachRecord(in: url) { unix.append($0.unix) }
        #expect(unix == Array(1_000..<1_009) + Array(2_000..<2_005))
        #expect(stats.notifications == first.count + second.count)
        #expect(stats.frames.frames == 14)
        #expect(stats.frames.droppedBytes > 0)
    }

    @Test("Eine kaputte Zeile im Export fällt beim Lesen auf")
    func readBrokenLine() throws {
        let url = temporaryURL(".ndjson.gz")
        defer { try? FileManager.default.removeItem(at: url) }
        let writer = try GzipFileWriter(url: url)
        try writer.write(Array("""
            {"kind":"header","format":"fitness-app-export","version":1}
            {"kind":"notification","id":1,"sessionId":"s","char":"data","receivedAt":1000,"block":null,"bytes":"qg=="}
            {"kind":"notification","id":2,"sessi

            """.utf8))
        try writer.finish()
        var read = 0
        #expect(throws: ExportReadError.invalidLine) {
            try Exporter.forEachNotification(in: url) { _ in read += 1 }
        }
        #expect(read == 1)
    }

    @Test("Eine lange Zeile über viele Stücke wird richtig gelesen")
    func longLineAcrossChunks() throws {
        let url = temporaryURL(".ndjson.gz")
        defer { try? FileManager.default.removeItem(at: url) }
        let writer = try GzipFileWriter(url: url)
        // A session line of 300 KB spans several 64-KB chunks of the decompressed stream.
        let filler = String(repeating: "x", count: 300_000)
        try writer.write(Array("""
            {"kind":"session","report":"\(filler)"}
            {"kind":"notification","id":1,"sessionId":"s","char":"data","receivedAt":1000,"block":null,"bytes":"qg=="}

            """.utf8))
        try writer.finish()
        var read: [StoredNotification] = []
        try Exporter.forEachNotification(in: url) { read.append($0) }
        #expect(read.map(\.id) == [1])
        #expect(try Exporter.verify(url).session == 1)
    }

    @Test("Eine Zeile über der Grenze bricht das Lesen ab")
    func lineTooLong() throws {
        let url = temporaryURL(".ndjson.gz")
        defer { try? FileManager.default.removeItem(at: url) }
        let writer = try GzipFileWriter(url: url)
        try writer.write([UInt8](repeating: 0x61, count: Exporter.maxLineLength + 1))
        try writer.finish()
        #expect(throws: ExportReadError.lineTooLong) { try Exporter.verify(url) }
        #expect(throws: ExportReadError.lineTooLong) { try Exporter.forEachNotification(in: url) { _ in } }
    }

    @Test("Der erste Fehler beendet das Lesen, spätere Zeilen werden nicht mehr gelesen")
    func firstErrorStops() throws {
        let url = temporaryURL(".ndjson.gz")
        defer { try? FileManager.default.removeItem(at: url) }
        let writer = try GzipFileWriter(url: url)
        try writer.write(Array("kein json\n".utf8))
        try writer.write([UInt8](repeating: 0x61, count: Exporter.maxLineLength + 1))
        try writer.finish()
        #expect(throws: ExportReadError.invalidLine) { try Exporter.forEachNotification(in: url) { _ in } }
    }

    @Test("Export enthält Kopf, Sitzungen und alle Pakete unverändert")
    func fullExport() async throws {
        let (store, notifications) = try await filledStore()
        let url = temporaryURL(".ndjson.gz")
        defer { try? FileManager.default.removeItem(at: url) }
        let now = Date(timeIntervalSince1970: 1_765_300_000)
        let result = try await Exporter.write(store: store, to: url, appVersion: "0.3.0", now: now, batchSize: 7)
        #expect(result.sessions == 1)
        #expect(result.notifications == 23)

        let check = try Exporter.verify(url)
        #expect(check.matches(result))

        let objects = try lines(url)
        #expect(objects.count == 25)
        #expect(objects[0]["kind"] as? String == "header")
        #expect(objects[0]["format"] as? String == "fitness-app-export")
        #expect(objects[0]["version"] as? Int == 1)
        #expect(objects[0]["appVersion"] as? String == "0.3.0")
        #expect(objects[1]["kind"] as? String == "session")
        #expect(objects[1]["appVersion"] as? String == "0.0.0")

        for (index, object) in objects.dropFirst(2).enumerated() {
            let original = notifications[index]
            #expect(object["kind"] as? String == "notification")
            #expect(object["id"] as? Int == index + 1)
            #expect(object["sessionId"] as? String == original.sessionID)
            #expect(object["char"] as? String == original.characteristic.rawValue)
            #expect(object["receivedAt"] as? Int64 == SQLiteStore.millis(original.receivedAt))
            #expect(object["block"] as? Int == original.block)
            let bytes = Data(base64Encoded: object["bytes"] as! String).map { [UInt8]($0) }
            #expect(bytes == original.bytes)
        }
    }

    @Test("Die Sitzungszeile lässt sich wieder als Bericht lesen")
    func sessionLineDecodes() async throws {
        let (store, _) = try await filledStore()
        let url = temporaryURL(".ndjson.gz")
        defer { try? FileManager.default.removeItem(at: url) }
        _ = try await Exporter.write(store: store, to: url, appVersion: "0.3.0")
        let line = String(decoding: try decompress(url), as: UTF8.self).split(separator: "\n")[1]
        let report = try SessionReport.decoder().decode(SessionReport.self, from: Data(line.utf8))
        #expect(report == (try await store.sessions()).first)
    }

    @Test("Ein leerer Speicher ergibt eine Datei nur mit Kopfzeile")
    func emptyExport() async throws {
        let store = try SQLiteStore(path: temporaryURL(".sqlite").path)
        let url = temporaryURL(".ndjson.gz")
        defer { try? FileManager.default.removeItem(at: url) }
        let result = try await Exporter.write(store: store, to: url, appVersion: "0.3.0")
        #expect(result.notifications == 0 && result.sessions == 0)
        let check = try Exporter.verify(url)
        #expect(check.header == 1 && check.matches(result))
    }

    @Test("Scheitert der Export, bleibt keine halbe Datei liegen")
    func failureLeavesNoFile() async throws {
        let store = try SQLiteStore(path: temporaryURL(".sqlite").path)
        let url = temporaryURL("-fehlt").appendingPathComponent("export.ndjson.gz")
        await #expect(throws: (any Error).self) {
            _ = try await Exporter.write(store: store, to: url, appVersion: "0.3.0")
        }
        #expect(!FileManager.default.fileExists(atPath: url.path))
    }

    @Test("Kaputte Zeilen werden beim Prüfen gezählt")
    func verifyCountsInvalid() throws {
        let url = temporaryURL(".ndjson.gz")
        defer { try? FileManager.default.removeItem(at: url) }
        let writer = try GzipFileWriter(url: url)
        try writer.write(Array("{\"kind\":\"header\",\"format\":\"fitness-app-export\"}\nkein json\n{\"kind\":\"notification\",\"bytes\":\"%%%\"}\n".utf8))
        try writer.finish()
        let check = try Exporter.verify(url)
        #expect(check.header == 1 && check.invalid == 2 && check.notification == 0)
    }

    @Test("JSON-Strings werden korrekt maskiert")
    func jsonEscaping() throws {
        let value = "a\"b\\c\nd\u{01}é🙂"
        let json = Exporter.jsonString(value)
        let decoded = try JSONSerialization.jsonObject(with: Data("[\(json)]".utf8)) as? [String]
        #expect(decoded == [value])
    }

    @Test("Dateiname mit Datum und Uhrzeit")
    func fileName() {
        let date = Date(timeIntervalSince1970: 1_765_290_600) // 2025-12-09 14:30 UTC
        #expect(Exporter.fileName(at: date, timeZone: TimeZone(identifier: "UTC")!) == "fitness-export-2025-12-09-1430.ndjson.gz")
    }
}
