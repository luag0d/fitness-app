import BandKit
import Foundation
import Observation

/// The profile from the settings, kept as profil.json next to the database in the folder
/// "Daten": only on this iPhone, excluded from backups. Not in UserDefaults, because
/// height, weight and birth year are health data like the measurements.
@MainActor
@Observable
final class ProfileStore {
    private(set) var profile: Profile
    private(set) var saveError: String?

    static let fileName = "profil.json"

    init() {
        profile = Self.load() ?? Profile()
    }

    static var currentYear: Int {
        Calendar.current.component(.year, from: Date())
    }

    /// Applies a change, limits the values to their ranges and saves at once.
    func update(_ change: (inout Profile) -> Void) {
        var next = profile
        change(&next)
        next = next.clamped(year: Self.currentYear)
        guard next != profile else { return }
        profile = next
        save()
    }

    private static func fileURL() throws -> URL {
        try StoreLocation.directory().appendingPathComponent(fileName)
    }

    private static func load() -> Profile? {
        guard let url = try? fileURL(), let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Profile.self, from: data)
    }

    private func save() {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(profile)
            try data.write(to: try Self.fileURL(),
                           options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            saveError = nil
        } catch {
            saveError = "Profil lässt sich nicht speichern: \(error.localizedDescription)"
        }
    }
}
