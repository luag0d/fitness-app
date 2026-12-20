import Foundation

/// GATT layout of the band. The app layer maps these to Core Bluetooth.
public enum BandUUID {
    public static func make(_ index: Int) -> String { "6108000\(index)-8d6d-82b8-614a-1c8cb0f8dcc6" }
    public static let service = make(1)
    /// Commands are written here.
    public static let write = make(2)
}

/// Recognises the band while scanning: by its advertised service or, as a fallback, by its
/// name "WHOOP " plus the 9 letters or digits of the serial number (some firmware versions
/// omit the service). Other devices whose name merely starts with "WHOOP" are not offered.
public enum BandAdvertisement {
    public static let namePrefix = "WHOOP "
    static let serialLength = 9

    public static func matches(name: String?, serviceUUIDs: [String]) -> Bool {
        if serviceUUIDs.contains(where: { $0.caseInsensitiveCompare(BandUUID.service) == .orderedSame }) {
            return true
        }
        guard let name = name?.uppercased(), name.hasPrefix(namePrefix) else { return false }
        let serial = name.dropFirst(namePrefix.count)
        return serial.count == serialLength && serial.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber) }
    }
}

/// Characteristics the app subscribes to, with the short name used in storage and exports.
public enum Characteristic: String, Codable, CaseIterable, Sendable {
    case cmd
    case event
    case data

    public var uuid: String {
        switch self {
        case .cmd: BandUUID.make(3)
        case .event: BandUUID.make(4)
        case .data: BandUUID.make(5)
        }
    }
}

/// Writes to the band. Implemented with Core Bluetooth in the app, faked in tests.
/// Notifications travel the other way via `SyncSession.receive`.
public protocol BandTransport: Sendable {
    /// Writes one frame. With `withResponse` it returns only after the band confirmed the write.
    func write(_ bytes: [UInt8], withResponse: Bool) async throws
}

/// One BLE notification exactly as received: the lossless raw layer.
public struct RawNotification: Equatable, Sendable {
    public var sessionID: String
    public var characteristic: Characteristic
    public var receivedAt: Date
    /// Running block number during a download, otherwise nil.
    public var block: Int?
    public var bytes: [UInt8]

    public init(sessionID: String, characteristic: Characteristic, receivedAt: Date, block: Int?, bytes: [UInt8]) {
        self.sessionID = sessionID
        self.characteristic = characteristic
        self.receivedAt = receivedAt
        self.block = block
        self.bytes = bytes
    }
}

/// Durable storage of raw notifications and session reports.
public protocol RawStore: Sendable {
    /// Must return only after the batch is durably committed: a block is acknowledged afterwards.
    func append(_ batch: [RawNotification]) async throws
    func saveSession(_ report: SessionReport) async throws
}
