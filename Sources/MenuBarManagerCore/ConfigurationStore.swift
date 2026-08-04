import Foundation

public protocol ConfigurationStoring: Sendable {
    func load() -> SavedConfiguration?
    func save(_ configuration: SavedConfiguration)
}

public struct UserDefaultsConfigurationStore: ConfigurationStoring, @unchecked Sendable {
    private let defaults: UserDefaults
    private let key: String

    public init(
        defaults: UserDefaults = .standard,
        key: String = "menu-bar-manager.configuration"
    ) {
        self.defaults = defaults
        self.key = key
    }

    public func load() -> SavedConfiguration? {
        guard let data = defaults.data(forKey: key) else {
            return nil
        }

        return try? JSONDecoder().decode(SavedConfiguration.self, from: data)
    }

    public func save(_ configuration: SavedConfiguration) {
        guard let data = try? JSONEncoder().encode(configuration) else {
            return
        }

        defaults.set(data, forKey: key)
    }
}
