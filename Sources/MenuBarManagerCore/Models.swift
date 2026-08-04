import Foundation

public struct BarItem: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public var title: String
    public var bundleIdentifier: String
    public var isVisible: Bool

    public init(
        id: UUID = UUID(),
        title: String,
        bundleIdentifier: String = "",
        isVisible: Bool = true
    ) {
        self.id = id
        self.title = title
        self.bundleIdentifier = bundleIdentifier
        self.isVisible = isVisible
    }
}

public struct BarProfile: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public var name: String
    public var items: [BarItem]

    public init(
        id: UUID = UUID(),
        name: String,
        items: [BarItem] = []
    ) {
        self.id = id
        self.name = name
        self.items = items
    }
}

public struct SavedConfiguration: Codable, Equatable, Sendable {
    public var profiles: [BarProfile]
    public var selectedProfileID: UUID

    public init(profiles: [BarProfile], selectedProfileID: UUID) {
        self.profiles = profiles
        self.selectedProfileID = selectedProfileID
    }
}

public enum ConfigurationDefaults {
    public static let starterItems: [BarItem] = [
        BarItem(title: "Cloud sync", bundleIdentifier: "com.example.cloud-sync"),
        BarItem(title: "Password manager", bundleIdentifier: "com.example.password-manager"),
        BarItem(title: "Audio controls", bundleIdentifier: "com.example.audio-controls")
    ]

    public static func starterConfiguration() -> SavedConfiguration {
        let profile = BarProfile(name: "Work", items: starterItems)
        return SavedConfiguration(profiles: [profile], selectedProfileID: profile.id)
    }
}
