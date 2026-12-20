import Foundation

/// When to remind the user to export. The export is the only backup: the database is
/// excluded from device backups.
public enum ExportReminder {
    /// True if there was no export yet, the last one is `days` days or more ago, or it
    /// lies in the future (clock changed).
    public static func isDue(lastExportAt: Date?, now: Date, days: Int = 7) -> Bool {
        AutoSyncPolicy.olderThan(TimeInterval(days * 86_400), lastExportAt, now)
    }
}
