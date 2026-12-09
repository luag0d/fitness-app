import Foundation

/// Version, build number and commit of the installed build, read from Info.plist.
/// Build number and commit are set by the GitHub Actions build, so the screen
/// shows which build is installed.
enum AppInfo {
    static var version: String { string(for: "CFBundleShortVersionString") }
    static var build: String { string(for: "CFBundleVersion") }
    static var commit: String { string(for: "WhoopCommit") }

    private static func string(for key: String) -> String {
        Bundle.main.object(forInfoDictionaryKey: key) as? String ?? "–"
    }
}
