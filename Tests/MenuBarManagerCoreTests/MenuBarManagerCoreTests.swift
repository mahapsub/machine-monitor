import XCTest
@testable import MenuBarManagerCore

final class MenuBarManagerCoreTests: XCTestCase {
    func testConfigurationRoundTripsThroughJSON() throws {
        let item = BarItem(
            title: "Calendar",
            bundleIdentifier: "com.example.calendar",
            isVisible: false
        )
        let profile = BarProfile(name: "Focus", items: [item])
        let configuration = SavedConfiguration(
            profiles: [profile],
            selectedProfileID: profile.id
        )

        let data = try JSONEncoder().encode(configuration)
        let decoded = try JSONDecoder().decode(SavedConfiguration.self, from: data)

        XCTAssertEqual(decoded, configuration)
    }

    @MainActor
    func testModelTogglesVisibilityAndPersists() {
        let defaults = UserDefaults(suiteName: #function)!
        let store = UserDefaultsConfigurationStore(defaults: defaults)
        let model = MenuBarManagerModel(store: store)
        let itemID = model.selectedProfile.items[0].id

        model.setVisibility(false, for: itemID)

        XCTAssertEqual(model.visibleCount, 2)
        XCTAssertEqual(model.hiddenCount, 1)
        XCTAssertEqual(store.load()?.profiles[0].items[0].isVisible, false)
    }

    @MainActor
    func testModelCanAddAndDeleteProfiles() {
        let defaults = UserDefaults(suiteName: #function)!
        let model = MenuBarManagerModel(
            store: UserDefaultsConfigurationStore(defaults: defaults)
        )

        model.addProfile()
        XCTAssertEqual(model.profiles.count, 2)

        model.deleteSelectedProfile()
        XCTAssertEqual(model.profiles.count, 1)
    }

    func testMachineMetricsProviderReturnsSystemFacts() {
        let metrics = MachineMetricsProvider().snapshot(now: Date(timeIntervalSince1970: 0))

        XCTAssertFalse(metrics.hostName.isEmpty)
        XCTAssertFalse(metrics.processorName.isEmpty)
        XCTAssertFalse(metrics.operatingSystem.isEmpty)
        XCTAssertFalse(metrics.architecture.isEmpty)
        XCTAssertGreaterThan(metrics.logicalCores, 0)
        XCTAssertGreaterThan(metrics.physicalCores, 0)
        XCTAssertGreaterThan(metrics.memoryTotalBytes, 0)
        XCTAssertGreaterThanOrEqual(metrics.memoryUsedBytes, 0)
        XCTAssertGreaterThanOrEqual(metrics.memoryUsage, 0)
        XCTAssertLessThanOrEqual(metrics.memoryUsage, 1)
        XCTAssertEqual(metrics.updatedAt, Date(timeIntervalSince1970: 0))
    }
}
