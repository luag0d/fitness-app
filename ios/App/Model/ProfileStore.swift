import BandKit
import Foundation
import Observation

/// The profile from the settings, kept as profil.json next to the database in the folder
/// "Daten": only on this iPhone, excluded from backups. Not in UserDefaults, because
/// height, weight and birth year are health data like the measurements.
///
/// The file is readable only after the first unlock. When iOS starts the app in the
/// background before that, loading fails; the store then keeps the defaults in memory,
/// never saves over the file and tries again when the app comes to the foreground.
@MainActor
@Observable
final class ProfileStore {
    private(set) var profile = Profile()
    private(set) var problem: String?
    /// True once the file was read or is known not to exist. Only then is saving safe.
    @ObservationIgnored private var loaded = false

    static let fileName = "profil.json"

    init() {
        reloadIfNeeded()
    }

    static var currentYear: Int {
        Calendar.current.component(.year, from: Date())
    }

    /// Reads the file if that has not worked yet. Called at launch and whenever the app
    /// becomes active.
    func reloadIfNeeded() {
        guard !loaded else { return }
        switch Self.load() {
        case .missing:
            loaded = true
            problem = nil
        case let .found(stored):
            profile = stored
            loaded = true
            problem = nil
        case let .failed(message):
            problem = message
        }
    }

    /// Applies a change, limits the values to their ranges and saves at once. Refuses
    /// while the stored profile could not be read, so it is never overwritten.
    func update(_ change: (inout Profile) -> Void) {
        reloadIfNeeded()
        guard loaded else { return }
        var next = profile
        change(&next)
        next = next.clamped(year: Self.currentYear)
        guard next != profile else { return }
        profile = next
        save()
    }

    private enum LoadResult {
        case missing
        case found(Profile)
        case failed(String)
    }

    private static func fileURL() throws -> URL {
        try StoreLocation.directory().appendingPathComponent(fileName)
    }

    private static func load() -> LoadResult {
        do {
            let url = try fileURL()
            guard FileManager.default.fileExists(atPath: url.path) else { return .missing }
            let data = try Data(contentsOf: url)
            return .found(try JSONDecoder().decode(Profile.self, from: data))
        } catch {
            return .failed("Profil lässt sich nicht lesen, Änderungen werden nicht gespeichert: \(error.localizedDescription)")
        }
    }

    private func save() {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(profile)
            try data.write(to: try Self.fileURL(),
                           options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            problem = nil
        } catch {
            problem = "Profil lässt sich nicht speichern: \(error.localizedDescription)"
        }
    }
}
