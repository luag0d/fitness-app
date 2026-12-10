// Durable local storage in SQLite. Nothing ever leaves the device.
//
// Tables:
//   notifications  every BLE notification exactly as received (lossless raw layer)
//   sessions       one report per connection with its measurements (JSON)
//
// WAL with synchronous=FULL: once `append` returns, the batch survives a crash or
// power loss. Only then may a block be acknowledged.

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

public actor SQLiteStore: RawStore {
    public static let schemaVersion: Int32 = 1

    // Only touched from the actor and from deinit, when no other reference exists.
    private nonisolated(unsafe) let db: OpaquePointer
    private nonisolated(unsafe) var insertStatement: OpaquePointer?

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
        try Self.execute(handle, """
            PRAGMA journal_mode = WAL;
            PRAGMA synchronous = FULL;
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

    static func millis(_ date: Date) -> Int64 {
        Int64((date.timeIntervalSince1970 * 1000).rounded())
    }
}
