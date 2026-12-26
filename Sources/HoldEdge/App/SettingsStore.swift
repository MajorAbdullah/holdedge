import HoldEdgeCore
import Foundation

/// Keeps the user's settings between launches.
@MainActor
final class SettingsStore {
    private static let key = "settings"
    /// Nil keeps settings in memory only, for tests and trial runs.
    private let defaults: UserDefaults?

    init(defaults: UserDefaults?) {
        self.defaults = defaults
    }

    func load() -> PadSettings {
        guard let data = defaults?.data(forKey: Self.key),
              let settings = try? JSONDecoder().decode(PadSettings.self, from: data)
        else { return .defaults }
        return settings
    }

    func save(_ settings: PadSettings) {
        guard let defaults, let data = try? JSONEncoder().encode(settings) else { return }
        defaults.set(data, forKey: Self.key)
    }
}
