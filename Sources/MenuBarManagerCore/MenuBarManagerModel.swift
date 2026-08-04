import Combine
import Foundation

@MainActor
public final class MenuBarManagerModel: ObservableObject {
    @Published public private(set) var profiles: [BarProfile]
    @Published public var selectedProfileID: UUID {
        didSet {
            persist()
        }
    }

    private let store: any ConfigurationStoring

    public init(store: any ConfigurationStoring = UserDefaultsConfigurationStore()) {
        self.store = store

        let configuration = store.load() ?? ConfigurationDefaults.starterConfiguration()
        let profiles = configuration.profiles.isEmpty
            ? ConfigurationDefaults.starterConfiguration().profiles
            : configuration.profiles

        self.profiles = profiles
        self.selectedProfileID = profiles.contains(where: { $0.id == configuration.selectedProfileID })
            ? configuration.selectedProfileID
            : profiles[0].id

        if store.load() == nil {
            persist()
        }
    }

    public var selectedProfile: BarProfile {
        profiles.first(where: { $0.id == selectedProfileID }) ?? profiles[0]
    }

    public var visibleCount: Int {
        selectedProfile.items.filter(\.isVisible).count
    }

    public var hiddenCount: Int {
        selectedProfile.items.filter { !$0.isVisible }.count
    }

    public func setVisibility(_ isVisible: Bool, for itemID: UUID) {
        updateSelectedProfile { profile in
            guard let index = profile.items.firstIndex(where: { $0.id == itemID }) else {
                return
            }

            profile.items[index].isVisible = isVisible
        }
    }

    public func addItem(title: String, bundleIdentifier: String) {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else {
            return
        }

        updateSelectedProfile { profile in
            profile.items.append(
                BarItem(
                    title: trimmedTitle,
                    bundleIdentifier: bundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
                )
            )
        }
    }

    public func removeItems(at offsets: IndexSet) {
        updateSelectedProfile { profile in
            for offset in offsets.sorted(by: >) {
                profile.items.remove(at: offset)
            }
        }
    }

    public func addProfile() {
        let profile = BarProfile(name: "Profile \(profiles.count + 1)")
        profiles.append(profile)
        selectedProfileID = profile.id
        persist()
    }

    public func deleteSelectedProfile() {
        guard profiles.count > 1,
              let selectedIndex = profiles.firstIndex(where: { $0.id == selectedProfileID }) else {
            return
        }

        profiles.remove(at: selectedIndex)
        selectedProfileID = profiles[max(0, selectedIndex - 1)].id
        persist()
    }

    public func renameSelectedProfile(to name: String) {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            return
        }

        updateSelectedProfile { profile in
            profile.name = trimmedName
        }
    }

    public func showAllItems() {
        updateSelectedProfile { profile in
            profile.items = profile.items.map { item in
                var item = item
                item.isVisible = true
                return item
            }
        }
    }

    public func hideAllItems() {
        updateSelectedProfile { profile in
            profile.items = profile.items.map { item in
                var item = item
                item.isVisible = false
                return item
            }
        }
    }

    private func updateSelectedProfile(_ update: (inout BarProfile) -> Void) {
        guard let index = profiles.firstIndex(where: { $0.id == selectedProfileID }) else {
            return
        }

        update(&profiles[index])
        persist()
    }

    private func persist() {
        store.save(
            SavedConfiguration(
                profiles: profiles,
                selectedProfileID: selectedProfileID
            )
        )
    }
}
