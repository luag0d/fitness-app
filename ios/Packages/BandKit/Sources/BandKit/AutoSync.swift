// When the app synchronises on its own (step 4, docs/schritt-4-sync-hintergrund.md).
// iOS gives a background app no timers, only short wake-ups: a connection, a packet
// from the band, a background refresh, the app coming to the foreground. Every
// wake-up asks this policy whether a full download is due. Pure logic: the caller
// passes the current time, so it is testable without a clock.

import Foundation

/// Why a download started. Stored per download in the report.
public enum SyncTrigger: String, Codable, CaseIterable, Sendable {
    /// Started by hand in the app.
    case manual
    /// A new connection is ready (handshake done).
    case connected
    /// The app came to the foreground.
    case foreground
    /// A packet from the band arrived outside a download and woke the app.
    case bandActivity
    /// iOS granted a background refresh.
    case backgroundRefresh
}

public struct AutoSyncPolicy: Equatable, Sendable {
    /// Minimum age of the last completed sync before opening the app syncs again.
    public var foregroundInterval: TimeInterval
    /// Minimum age of the last completed sync before a background wake-up syncs again.
    public var backgroundInterval: TimeInterval
    /// Minimum age of the last attempt, so a failing download does not restart on every wake-up.
    public var retryInterval: TimeInterval
    /// Wait before the next connection attempt after failures in a row; the last value repeats.
    public var reconnectDelays: [Duration]

    public init(foregroundInterval: TimeInterval, backgroundInterval: TimeInterval,
                retryInterval: TimeInterval, reconnectDelays: [Duration]) {
        self.foregroundInterval = foregroundInterval
        self.backgroundInterval = backgroundInterval
        self.retryInterval = retryInterval
        self.reconnectDelays = reconnectDelays
    }

    public static let standard = AutoSyncPolicy(
        foregroundInterval: 5 * 60,
        backgroundInterval: 15 * 60,
        retryInterval: 5 * 60,
        reconnectDelays: [.zero, .seconds(5), .seconds(30), .seconds(120), .seconds(300)]
    )

    /// Whether a full download should start now.
    /// - Parameters:
    ///   - lastCompletedAt: end of the last download that reached the end of the data (or went idle).
    ///   - lastAttemptAt: start of the last download, whatever its outcome.
    public func shouldSync(_ trigger: SyncTrigger, now: Date, lastCompletedAt: Date?, lastAttemptAt: Date?,
                           isReady: Bool, isDownloading: Bool) -> Bool {
        guard isReady, !isDownloading else { return false }
        switch trigger {
        case .manual, .connected:
            return true
        case .foreground:
            return Self.olderThan(foregroundInterval, lastCompletedAt, now)
                && Self.olderThan(retryInterval, lastAttemptAt, now)
        case .bandActivity, .backgroundRefresh:
            return Self.olderThan(backgroundInterval, lastCompletedAt, now)
                && Self.olderThan(retryInterval, lastAttemptAt, now)
        }
    }

    /// Wait before reconnecting. 0 failures means a normal disconnect (out of range):
    /// reconnect at once, iOS keeps the request open until the band is back.
    public func reconnectDelay(failuresInRow: Int) -> Duration {
        guard failuresInRow > 0, !reconnectDelays.isEmpty else { return .zero }
        return reconnectDelays[min(failuresInRow - 1, reconnectDelays.count - 1)]
    }

    /// True if `date` is missing, older than `interval`, or in the future (clock changed).
    static func olderThan(_ interval: TimeInterval, _ date: Date?, _ now: Date) -> Bool {
        guard let date else { return true }
        let age = now.timeIntervalSince(date)
        return age >= interval || age < 0
    }
}
