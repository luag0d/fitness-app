import Foundation

public struct CommandResponse: Codable, Equatable, Sendable {
    public var command: String
    /// Payload of the response as hex, nil if the band did not answer.
    public var response: String?
}

public struct ConnectionInfo: Codable, Equatable, Sendable {
    public var startedAt: Date
    public var deviceName: String
    public var gattConnectMs: Int?
    public var bondWriteMs: Int?
    public var bonded = false
    /// The first reading after connecting is stale; it only counts as a sign of life.
    public var firstBatteryResponse: String?
    public var responses: [CommandResponse] = []
    public var batteryPercent: Double?
    /// From the start of bonding until ready for a download.
    public var prepareMs: Int?
}

public struct StorageCounts: Codable, Equatable, Sendable {
    public var written: Int
    public var writtenBytes: Int
    public var pending: Int
    /// Packets outside a download over the limit per minute, neither stored nor parsed.
    /// Missing in reports before 0.8.0.
    public var droppedOutsideDownload: Int?
}

/// Measurements of one connection: what the app shows and what the report contains.
public struct SessionReport: Codable, Equatable, Sendable {
    public var id: String
    public var appVersion: String
    public var connection: ConnectionInfo
    /// The most recent finished downloads (at most `SyncSession.keptDownloads`).
    public var downloads: [DownloadSummary]
    /// All finished downloads of this connection; nil in reports from before step 4.
    public var downloadsTotal: Int?
    /// Records of all finished full downloads of this connection; nil in reports from before step 4.
    public var recordsTotal: Int?
    public var current: DownloadSummary?
    public var storage: StorageCounts
    public var reassembler: [String: ReassemblerStats]
    public var log: [String]

    /// The most recent download, running or finished.
    public var latestDownload: DownloadSummary? { current ?? downloads.last }

    public static func encoder(pretty: Bool = false) -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = pretty ? [.prettyPrinted, .sortedKeys] : [.sortedKeys]
        return encoder
    }

    public static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
