// Durable local storage in SQLite. Nothing ever leaves the device.
//
// Tables:
//   notifications  every BLE notification exactly as received (lossless raw layer)
//   sessions       one report per connection with its measurements (JSON)
//   heart_seconds  heart rate per second, derived from the notifications (schema 2)
//   motion_seconds position per second, derived from the notifications (schema 3)
//   derive_state   where deriving continues (schema 2)
//
// Derived tables can be dropped and rebuilt from the notifications at any time.
//
// WAL with synchronous=FULL: once `append` returns, the batch survives a crash or
// power loss. Only then may a block be acknowledged. On Apple platforms only fullfsync
// also flushes the cache of the storage; without it a power loss could still lose the batch.

import Foundation
#if canImport(SQLite3)
import SQLite3
#else
import CSQLite
#endif

public struct SQLiteError: Error, CustomStringConvertible, Sendable {
    public let code: Int32
    public let message: String
    public var description: String { "SQLite \(code): \(message)" }
}

/// A stored notification with its row id, for exports.
public struct StoredNotification: Equatable, Sendable {
    public let id: Int64
    public let notification: RawNotification

    public init(id: Int64, notification: RawNotification) {
        self.id = id
        self.notification = notification
    }
}

/// Result of one step of deriving.
public struct DeriveProgress: Equatable, Sendable {
    public let notifications: Int
    public let samples: Int
    /// Records in a format other than `HistoricalRecord.confirmedVersion`, not derived.
    public let otherVersions: Int
    /// True when this step reached the newest stored notification.
    public let finished: Bool
}

public actor SQLiteStore: RawStore {
    public static let schemaVersion: Int32 = 3

    // Only touched from the actor and from deinit, when no other reference exists.
    private nonisolated(unsafe) let db: OpaquePointer
    private nonisolated(unsafe) var insertStatement: OpaquePointer?
    /// Reader of a running derivation and the last notification it has read.
    private typealias PendingDerive = (reader: RecordReader, lastRead: Int64)
    private var heartReader: PendingDerive?
    private var motionReader: PendingDerive?

    public init(path: String) throws {
        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX
        let status = sqlite3_open_v2(path, &handle, flags, nil)
        guard status == SQLITE_OK, let handle else {
            let message = handle.map { String(cString: sqlite3_errmsg($0)) } ?? "open failed"
            sqlite3_close_v2(handle)
            throw SQLiteError(code: status, message: message)
        }
        db = handle
        // A file system without WAL would silently keep the old journal.
        guard try Self.text(handle, "PRAGMA journal_mode = WAL") == "wal" else {
            throw SQLiteError(code: SQLITE_ERROR, message: "journal_mode WAL not available")
        }
        try Self.execute(handle, """
            PRAGMA synchronous = FULL;
            PRAGMA fullfsync = ON;
            PRAGMA checkpoint_fullfsync = ON;
            CREATE TABLE IF NOT EXISTS notifications (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                session_id TEXT NOT NULL,
                characteristic TEXT NOT NULL,
                received_at INTEGER NOT NULL,
                block INTEGER,
                bytes BLOB NOT NULL
            );
            CREATE INDEX IF NOT EXISTS notifications_by_session ON notifications(session_id);
            CREATE TABLE IF NOT EXISTS sessions (
                id TEXT PRIMARY KEY,
                report TEXT NOT NULL,
                updated_at INTEGER NOT NULL
            );
            CREATE TABLE IF NOT EXISTS heart_seconds (
                unix INTEGER PRIMARY KEY,
                heart_rate INTEGER NOT NULL
            );
            CREATE TABLE IF NOT EXISTS motion_seconds (
                unix INTEGER PRIMARY KEY,
                x INTEGER NOT NULL,
                y INTEGER NOT NULL,
                z INTEGER NOT NULL
            );
            CREATE TABLE IF NOT EXISTS derive_state (
                key TEXT PRIMARY KEY,
                value INTEGER NOT NULL
            );
            PRAGMA user_version = \(Self.schemaVersion);
            """)
    }

    deinit {
        sqlite3_finalize(insertStatement)
        sqlite3_close_v2(db)
    }

    // MARK: - RawStore

    public func append(_ batch: [RawNotification]) async throws {
        guard !batch.isEmpty else { return }
        let statement = try preparedInsert()
        try execute("BEGIN IMMEDIATE")
        do {
            for notification in batch {
                sqlite3_reset(statement)
                sqlite3_clear_bindings(statement)
                bindText(statement, 1, notification.sessionID)
                bindText(statement, 2, notification.characteristic.rawValue)
                sqlite3_bind_int64(statement, 3, Self.millis(notification.receivedAt))
                if let block = notification.block {
                    sqlite3_bind_int64(statement, 4, Int64(block))
                } else {
                    sqlite3_bind_null(statement, 4)
                }
                notification.bytes.withUnsafeBytes { raw in
                    _ = sqlite3_bind_blob(statement, 5, raw.baseAddress, Int32(raw.count), Self.transient)
                }
                let status = sqlite3_step(statement)
                guard status == SQLITE_DONE else { throw error(status) }
            }
            sqlite3_reset(statement)
            try execute("COMMIT")
        } catch {
            sqlite3_reset(statement)
            try? execute("ROLLBACK")
            throw error
        }
    }

    public func saveSession(_ report: SessionReport) async throws {
        let json = String(decoding: try SessionReport.encoder().encode(report), as: UTF8.self)
        let statement = try prepare("INSERT OR REPLACE INTO sessions (id, report, updated_at) VALUES (?, ?, ?)")
        defer { sqlite3_finalize(statement) }
        bindText(statement, 1, report.id)
        bindText(statement, 2, json)
        sqlite3_bind_int64(statement, 3, Self.millis(Date()))
        let status = sqlite3_step(statement)
        guard status == SQLITE_DONE else { throw error(status) }
    }

    // MARK: - Reading

    public func notificationCount() throws -> Int {
        let statement = try prepare("SELECT COUNT(*) FROM notifications")
        defer { sqlite3_finalize(statement) }
        guard sqlite3_step(statement) == SQLITE_ROW else { throw error(sqlite3_errcode(db)) }
        return Int(sqlite3_column_int64(statement, 0))
    }

    /// Size of the database in bytes, raw notifications and derived tables included.
    /// `page_count` is the logical size, so pages still waiting in the WAL count too. The
    /// `-wal` file itself is not counted; after a checkpoint it keeps up to about 4 MB.
    public func databaseBytes() throws -> Int {
        let statement = try prepare("SELECT page_count * page_size FROM pragma_page_count(), pragma_page_size()")
        defer { sqlite3_finalize(statement) }
        guard sqlite3_step(statement) == SQLITE_ROW else { throw error(sqlite3_errcode(db)) }
        return Int(sqlite3_column_int64(statement, 0))
    }

    /// Notifications ordered by id, starting after `afterID`.
    public func notifications(after afterID: Int64, limit: Int) throws -> [StoredNotification] {
        let statement = try prepare("""
            SELECT id, session_id, characteristic, received_at, block, bytes
            FROM notifications WHERE id > ? ORDER BY id LIMIT ?
            """)
        defer { sqlite3_finalize(statement) }
        sqlite3_bind_int64(statement, 1, afterID)
        sqlite3_bind_int64(statement, 2, Int64(limit))
        var rows: [StoredNotification] = []
        while true {
            let status = sqlite3_step(statement)
            if status == SQLITE_DONE { break }
            guard status == SQLITE_ROW else { throw error(status) }
            let characteristic = Characteristic(rawValue: columnText(statement, 2)) ?? .data
            let block: Int? = sqlite3_column_type(statement, 4) == SQLITE_NULL
                ? nil : Int(sqlite3_column_int64(statement, 4))
            let count = Int(sqlite3_column_bytes(statement, 5))
            let bytes: [UInt8]
            if count > 0, let pointer = sqlite3_column_blob(statement, 5) {
                bytes = Array(UnsafeRawBufferPointer(start: pointer, count: count))
            } else {
                bytes = []
            }
            rows.append(StoredNotification(
                id: sqlite3_column_int64(statement, 0),
                notification: RawNotification(
                    sessionID: columnText(statement, 1),
                    characteristic: characteristic,
                    receivedAt: Date(timeIntervalSince1970: Double(sqlite3_column_int64(statement, 3)) / 1000),
                    block: block,
                    bytes: bytes
                )
            ))
        }
        return rows
    }

    /// All session reports, oldest first. Unreadable rows are skipped.
    public func sessions() throws -> [SessionReport] {
        let statement = try prepare("SELECT report FROM sessions ORDER BY id")
        defer { sqlite3_finalize(statement) }
        let decoder = SessionReport.decoder()
        var reports: [SessionReport] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            if let report = try? decoder.decode(SessionReport.self, from: Data(columnText(statement, 0).utf8)) {
                reports.append(report)
            }
        }
        return reports
    }

    // MARK: - Derived data

    private static let heartResumeKey = "heart_seconds.resume"

    /// Derives heart rates from at most `limit` notifications after the last run and saves
    /// them together with the point to continue from, in one transaction. Call repeatedly
    /// until `finished`; every call is short, so a running sync is not held up for long.
    /// Records read twice replace their earlier value; heart rate 0 and records of an
    /// unconfirmed format version are skipped.
    ///
    /// Between calls the reader stays in memory, so a frame split across two calls is not
    /// lost. The saved point is the last one without a half frame; after a restart the
    /// next run starts there and reads a few records again.
    public func deriveHeartRates(limit: Int = 2000) throws -> DeriveProgress {
        try derive(limit: limit, resumeKey: Self.heartResumeKey, pending: &heartReader,
                   insert: "INSERT OR REPLACE INTO heart_seconds (unix, heart_rate) VALUES (?, ?)") { record in
            record.heartRate > 0 ? [Int64(record.unix), Int64(record.heartRate)] : nil
        }
    }

    private static let motionResumeKey = "motion_seconds.resume"
    /// Positions are stored as integers in 1/10,000 g: half the space of REAL, and a step of
    /// 0.0001 g is far finer than the sensor resolves.
    private static let motionScale = MotionSample.storedScale

    /// Derives the position per second like `deriveHeartRates`, with its own point to
    /// continue from. Every record of the confirmed version with a valid position counts,
    /// heart rate 0 included: the seconds with a record show when the band was worn.
    public func deriveMotion(limit: Int = 2000) throws -> DeriveProgress {
        try derive(limit: limit, resumeKey: Self.motionResumeKey, pending: &motionReader,
                   insert: "INSERT OR REPLACE INTO motion_seconds (unix, x, y, z) VALUES (?, ?, ?, ?)") { record in
            record.motion.map { motion in
                [Int64(motion.unix)] + [motion.x, motion.y, motion.z].map { Int64(($0 * Self.motionScale).rounded()) }
            }
        }
    }

    /// One step of deriving, shared by the tables per second. Reads at most `limit`
    /// notifications with the reader of the running derivation (or from the point saved
    /// under `resumeKey`), turns every record of the confirmed version into the values bound
    /// to `insert` (nil skips the record) and saves them with the new point in one transaction.
    private func derive(limit: Int, resumeKey: String, pending: inout PendingDerive?, insert sql: String,
                        values: (HistoricalRecord) -> [Int64]?) throws -> DeriveProgress {
        var reader: RecordReader
        var lastRead: Int64
        if let running = pending {
            (reader, lastRead) = running
        } else {
            let saved = try stateValue(resumeKey) ?? 0
            reader = RecordReader(resumeAfter: saved)
            lastRead = saved
        }
        let rows = try notifications(after: lastRead, limit: limit)
        var samples: [[Int64]] = []
        var otherVersions = 0
        for row in rows {
            for record in reader.push(row) {
                guard record.version == HistoricalRecord.confirmedVersion else {
                    otherVersions += 1
                    continue
                }
                if let sample = values(record) {
                    samples.append(sample)
                }
            }
            lastRead = row.id
        }
        let resume = reader.resumeAfter

        let insert = try prepare(sql)
        defer { sqlite3_finalize(insert) }
        try execute("BEGIN IMMEDIATE")
        do {
            for sample in samples {
                sqlite3_reset(insert)
                for (index, value) in sample.enumerated() {
                    sqlite3_bind_int64(insert, Int32(index + 1), value)
                }
                let status = sqlite3_step(insert)
                guard status == SQLITE_DONE else { throw error(status) }
            }
            try setStateValue(resumeKey, resume)
            try execute("COMMIT")
        } catch {
            try? execute("ROLLBACK")
            pending = nil
            throw error
        }
        pending = (reader, lastRead)
        return DeriveProgress(notifications: rows.count, samples: samples.count, otherVersions: otherVersions,
                              finished: rows.count < limit)
    }

    /// Heart rates of the seconds in `from..<to`, in time order.
    public func heartSamples(from: UInt32, to: UInt32) throws -> [HeartSample] {
        let statement = try prepare("SELECT unix, heart_rate FROM heart_seconds WHERE unix >= ? AND unix < ? ORDER BY unix")
        defer { sqlite3_finalize(statement) }
        sqlite3_bind_int64(statement, 1, Int64(from))
        sqlite3_bind_int64(statement, 2, Int64(to))
        var samples: [HeartSample] = []
        while true {
            let status = sqlite3_step(statement)
            if status == SQLITE_DONE { break }
            guard status == SQLITE_ROW else { throw error(status) }
            samples.append(HeartSample(unix: UInt32(clamping: sqlite3_column_int64(statement, 0)),
                                       heartRate: UInt8(clamping: sqlite3_column_int64(statement, 1))))
        }
        return samples
    }

    /// Positions of the seconds in `from..<to`, in time order. A second counts when its time
    /// lies in the range, as in `heartSamples`; for that both dates round up to whole seconds.
    public func motionSamples(from: Date, to: Date) throws -> [MotionSample] {
        let statement = try prepare("SELECT unix, x, y, z FROM motion_seconds WHERE unix >= ? AND unix < ? ORDER BY unix")
        defer { sqlite3_finalize(statement) }
        sqlite3_bind_int64(statement, 1, Self.wholeSecond(atOrAfter: from))
        sqlite3_bind_int64(statement, 2, Self.wholeSecond(atOrAfter: to))
        var samples: [MotionSample] = []
        while true {
            let status = sqlite3_step(statement)
            if status == SQLITE_DONE { break }
            guard status == SQLITE_ROW else { throw error(status) }
            let axes = (1...3).map { Double(sqlite3_column_int64(statement, $0)) / Self.motionScale }
            samples.append(MotionSample(unix: UInt32(clamping: sqlite3_column_int64(statement, 0)),
                                        x: axes[0], y: axes[1], z: axes[2]))
        }
        return samples
    }

    /// Drops everything derived; the next run rebuilds it from the notifications.
    public func resetDerived() throws {
        heartReader = nil
        motionReader = nil
        try execute("BEGIN IMMEDIATE; DELETE FROM heart_seconds; DELETE FROM motion_seconds; DELETE FROM derive_state; COMMIT;")
    }

    private func stateValue(_ key: String) throws -> Int64? {
        let statement = try prepare("SELECT value FROM derive_state WHERE key = ?")
        defer { sqlite3_finalize(statement) }
        bindText(statement, 1, key)
        let status = sqlite3_step(statement)
        if status == SQLITE_DONE { return nil }
        guard status == SQLITE_ROW else { throw error(status) }
        return sqlite3_column_int64(statement, 0)
    }

    private func setStateValue(_ key: String, _ value: Int64) throws {
        let statement = try prepare("INSERT OR REPLACE INTO derive_state (key, value) VALUES (?, ?)")
        defer { sqlite3_finalize(statement) }
        bindText(statement, 1, key)
        sqlite3_bind_int64(statement, 2, value)
        let status = sqlite3_step(statement)
        guard status == SQLITE_DONE else { throw error(status) }
    }

    // MARK: - Helpers

    private func preparedInsert() throws -> OpaquePointer {
        if let insertStatement { return insertStatement }
        let statement = try prepare("""
            INSERT INTO notifications (session_id, characteristic, received_at, block, bytes)
            VALUES (?, ?, ?, ?, ?)
            """)
        insertStatement = statement
        return statement
    }

    private func prepare(_ sql: String) throws -> OpaquePointer {
        var statement: OpaquePointer?
        let status = sqlite3_prepare_v2(db, sql, -1, &statement, nil)
        guard status == SQLITE_OK, let statement else { throw error(status) }
        return statement
    }

    private func execute(_ sql: String) throws {
        try Self.execute(db, sql)
    }

    private static func execute(_ db: OpaquePointer, _ sql: String) throws {
        var message: UnsafeMutablePointer<CChar>?
        let status = sqlite3_exec(db, sql, nil, nil, &message)
        guard status == SQLITE_OK else {
            let text = message.map { String(cString: $0) } ?? String(cString: sqlite3_errmsg(db))
            sqlite3_free(message)
            throw SQLiteError(code: status, message: text)
        }
    }

    /// First column of the first row as text; nil without a row or for NULL.
    private static func text(_ db: OpaquePointer, _ sql: String) throws -> String? {
        var statement: OpaquePointer?
        let status = sqlite3_prepare_v2(db, sql, -1, &statement, nil)
        guard status == SQLITE_OK, let statement else {
            throw SQLiteError(code: status, message: String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(statement) }
        let step = sqlite3_step(statement)
        if step == SQLITE_DONE { return nil }
        guard step == SQLITE_ROW else {
            throw SQLiteError(code: step, message: String(cString: sqlite3_errmsg(db)))
        }
        return sqlite3_column_text(statement, 0).map { String(cString: $0) }
    }

    /// Current value of a pragma of this connection, for the tests. Only fixed names, never
    /// input from outside.
    func setting(_ pragma: String) throws -> String? {
        try Self.text(db, "PRAGMA \(pragma)")
    }

    private func error(_ status: Int32) -> SQLiteError {
        SQLiteError(code: status, message: String(cString: sqlite3_errmsg(db)))
    }

    private func bindText(_ statement: OpaquePointer, _ index: Int32, _ text: String) {
        _ = sqlite3_bind_text(statement, index, text, -1, Self.transient)
    }

    private func columnText(_ statement: OpaquePointer, _ index: Int32) -> String {
        guard let pointer = sqlite3_column_text(statement, index) else { return "" }
        return String(cString: pointer)
    }

    /// SQLITE_TRANSIENT: SQLite copies the bound value right away.
    private static var transient: sqlite3_destructor_type {
        unsafeBitCast(-1, to: sqlite3_destructor_type.self)
    }

    /// First whole second at or after `date`, limited to the range of `UInt32` seconds so
    /// that no date traps the conversion.
    private static func wholeSecond(atOrAfter date: Date) -> Int64 {
        let seconds = date.timeIntervalSince1970.rounded(.up)
        guard seconds > 0 else { return 0 }
        return Int64(min(seconds, Double(UInt32.max) + 1))
    }

    static func millis(_ date: Date) -> Int64 {
        Int64((date.timeIntervalSince1970 * 1000).rounded())
    }
}
