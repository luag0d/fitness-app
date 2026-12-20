// Export of all local data as one gzip-compressed NDJSON file.
//
// Line format (one JSON object per line):
//   {"kind":"header","format":"fitness-app-export","version":1,"appVersion":…,"createdAt":…}
//   {"kind":"session", …SessionReport…}
//   {"kind":"notification","id":…,"sessionId":…,"char":"data","receivedAt":<ms>,"block":…,"bytes":"<base64>"}
// Earlier exports carry the format name "whoop-app-export" with the same
// notification lines; an import reads both.

import Foundation

public enum ExportFormat {
    public static let name = "fitness-app-export"
    public static let version = 1
    /// Format names of earlier exports with the same line structure.
    public static let legacyNames = ["whoop-app-export"]
}

public struct ExportResult: Equatable, Sendable {
    public let url: URL
    public let sessions: Int
    public let notifications: Int
    public let compressedBytes: Int
}

/// Line counts of an export file read back from disk.
public struct ExportCheck: Equatable, Sendable {
    public var header = 0
    public var session = 0
    public var notification = 0
    public var invalid = 0
    public var format: String?

    /// True if the file has exactly one known header, no broken lines and the expected counts.
    public func matches(_ result: ExportResult) -> Bool {
        header == 1 && invalid == 0 && format == ExportFormat.name
            && session == result.sessions && notification == result.notifications
    }
}

public enum Exporter {
    /// e.g. fitness-export-2026-12-09-1430.ndjson.gz (local time).
    public static func fileName(at date: Date, timeZone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        func pad(_ value: Int?) -> String { String(format: "%02d", value ?? 0) }
        return "fitness-export-\(c.year ?? 0)-\(pad(c.month))-\(pad(c.day))-\(pad(c.hour))\(pad(c.minute)).ndjson.gz"
    }

    /// Writes everything in `store` to `url`. On failure the partial file is removed.
    public static func write(
        store: SQLiteStore,
        to url: URL,
        appVersion: String,
        now: Date = Date(),
        batchSize: Int = 5_000,
        progress: (@Sendable (Int) -> Void)? = nil
    ) async throws -> ExportResult {
        do {
            let writer = try GzipFileWriter(url: url)
            let encoder = SessionReport.encoder()
            encoder.outputFormatting.insert(.withoutEscapingSlashes)

            try writer.write(line(try encoder.encode(Header(appVersion: appVersion, createdAt: now))))

            let sessions = try await store.sessions()
            for report in sessions {
                try writer.write(line(try encoder.encode(SessionLine(report: report))))
            }

            var notifications = 0
            var lastID: Int64 = 0
            while true {
                let batch = try await store.notifications(after: lastID, limit: batchSize)
                guard let last = batch.last else { break }
                var chunk: [UInt8] = []
                chunk.reserveCapacity(batch.count * 200)
                for row in batch { chunk += notificationLine(row) }
                try writer.write(chunk)
                notifications += batch.count
                lastID = last.id
                progress?(notifications)
            }
            try writer.finish()
            return ExportResult(url: url, sessions: sessions.count, notifications: notifications,
                                compressedBytes: writer.compressedBytes)
        } catch {
            try? FileManager.default.removeItem(at: url)
            throw error
        }
    }

    /// Reads an export back and counts its lines per kind.
    public static func verify(_ url: URL) throws -> ExportCheck {
        var check = ExportCheck()
        func handle(_ line: ArraySlice<UInt8>) {
            guard let object = try? JSONSerialization.jsonObject(with: Data(line)) as? [String: Any],
                  let kind = object["kind"] as? String else {
                check.invalid += 1
                return
            }
            switch kind {
            case "header":
                check.header += 1
                check.format = object["format"] as? String
            case "session": check.session += 1
            case "notification":
                if let bytes = object["bytes"] as? String, Data(base64Encoded: bytes) != nil {
                    check.notification += 1
                } else {
                    check.invalid += 1
                }
            default: check.invalid += 1
            }
        }
        try forEachLine(in: url, handle)
        return check
    }

    /// Reads the notification lines of an export in file order, as stored notifications.
    /// Header and session lines are skipped. A line that is no JSON object, or a
    /// notification line with missing or wrong fields, throws.
    public static func forEachNotification(in url: URL, _ body: (StoredNotification) throws -> Void) throws {
        try forEachLine(in: url) { line in
            guard let object = try? JSONSerialization.jsonObject(with: Data(line)) as? [String: Any] else {
                throw ExportReadError.invalidLine
            }
            guard object["kind"] as? String == "notification" else { return }
            guard let id = (object["id"] as? NSNumber)?.int64Value,
                  let sessionID = object["sessionId"] as? String,
                  let characteristic = (object["char"] as? String).flatMap(Characteristic.init(rawValue:)),
                  let receivedAt = (object["receivedAt"] as? NSNumber)?.doubleValue,
                  let base64 = object["bytes"] as? String,
                  let bytes = Data(base64Encoded: base64) else {
                throw ExportReadError.invalidNotification
            }
            let notification = RawNotification(
                sessionID: sessionID, characteristic: characteristic,
                receivedAt: Date(timeIntervalSince1970: receivedAt / 1000),
                block: (object["block"] as? NSNumber)?.intValue, bytes: [UInt8](bytes))
            try body(StoredNotification(id: id, notification: notification))
        }
    }

    /// Reads the historical records of an export in file order with a `RecordReader`, as the
    /// store derives them: one reassembler per session, only the data characteristic, a half
    /// frame at the end of a session is dropped. For the tools on the PC.
    @discardableResult
    public static func forEachRecord(in url: URL, _ body: (HistoricalRecord) throws -> Void) throws -> ExportRecordStats {
        var reader = RecordReader()
        var notifications = 0
        try forEachNotification(in: url) { stored in
            notifications += 1
            for record in reader.push(stored) { try body(record) }
        }
        return ExportRecordStats(notifications: notifications, frames: reader.finish())
    }

    /// Longest line accepted when reading. A notification line has a few hundred bytes, a
    /// session line of this app well under 1 MB; older exports get room to spare.
    static let maxLineLength = 4 * 1024 * 1024

    /// Splits the decompressed file into lines without the newline; empty lines are skipped.
    /// Only the newly read part is searched for a newline, so a long line costs linear time.
    /// A line over `maxLineLength` throws, and the first error of `body` ends the reading.
    private static func forEachLine(in url: URL, _ body: (ArraySlice<UInt8>) throws -> Void) throws {
        var rest: [UInt8] = []
        try Gzip.forEachChunk(of: url) { chunk in
            var searchFrom = rest.count
            rest += chunk
            var start = 0
            while let newline = rest[searchFrom...].firstIndex(of: 0x0A) {
                guard newline - start <= maxLineLength else { throw ExportReadError.lineTooLong }
                if newline > start { try body(rest[start..<newline]) }
                start = newline + 1
                searchFrom = start
            }
            rest.removeSubrange(..<start)
            guard rest.count <= maxLineLength else { throw ExportReadError.lineTooLong }
        }
        if !rest.isEmpty { try body(rest[...]) }
    }
}

/// Counters of `Exporter.forEachRecord`.
public struct ExportRecordStats: Equatable, Sendable {
    public let notifications: Int
    /// Frames, dropped bytes and CRC errors over all sessions.
    public let frames: ReassemblerStats
}

public enum ExportReadError: Error, Equatable, Sendable {
    case invalidLine
    case invalidNotification
    /// A line longer than `Exporter.maxLineLength`.
    case lineTooLong
}

extension Exporter {

    // MARK: - Lines

    private struct Header: Encodable {
        let kind = "header"
        let format = ExportFormat.name
        let version = ExportFormat.version
        let appVersion: String
        let createdAt: Date
    }

    /// The session report with an added "kind" key.
    private struct SessionLine: Encodable {
        let report: SessionReport
        enum Key: String, CodingKey { case kind }
        func encode(to encoder: Encoder) throws {
            try report.encode(to: encoder)
            var container = encoder.container(keyedBy: Key.self)
            try container.encode("session", forKey: .kind)
        }
    }

    private static func line(_ json: Data) -> [UInt8] {
        [UInt8](json) + [0x0A]
    }

    /// Hand-built for speed: an export can hold millions of these lines.
    static func notificationLine(_ row: StoredNotification) -> [UInt8] {
        let n = row.notification
        var text = "{\"kind\":\"notification\",\"id\":\(row.id),\"sessionId\":\(jsonString(n.sessionID))"
        text += ",\"char\":\"\(n.characteristic.rawValue)\",\"receivedAt\":\(SQLiteStore.millis(n.receivedAt))"
        if let block = n.block { text += ",\"block\":\(block)" }
        text += ",\"bytes\":\"\(Data(n.bytes).base64EncodedString())\"}\n"
        return Array(text.utf8)
    }

    static func jsonString(_ value: String) -> String {
        var out = "\""
        for scalar in value.unicodeScalars {
            switch scalar {
            case "\"": out += "\\\""
            case "\\": out += "\\\\"
            case "\n": out += "\\n"
            case "\r": out += "\\r"
            case "\t": out += "\\t"
            case _ where scalar.value < 0x20: out += String(format: "\\u%04x", scalar.value)
            default: out.unicodeScalars.append(scalar)
            }
        }
        return out + "\""
    }
}
