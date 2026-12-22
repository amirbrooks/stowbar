import Foundation
import Testing
@testable import StowbarApp
@testable import StowbarCore

@MainActor
struct ShelfSettingsControllerTests {
    @Test
    func changingRetentionPersistsAndNotifies() throws {
        let directoryURL = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        let persistence = JSONStashConfigurationPersistence(
            fileURL: directoryURL.appendingPathComponent("stash-configuration.json", isDirectory: false)
        )
        var appliedConfiguration: StashConfiguration?
        let controller = ShelfSettingsController(
            configuration: .default,
            persistence: persistence,
            onChange: { appliedConfiguration = $0 }
        )

        controller.maxItems = 128
        controller.retentionPolicy = .untilDeleted

        let persistedConfiguration = try persistence.load()

        #expect(appliedConfiguration?.maxItems == 128)
        #expect(appliedConfiguration?.expirationInterval == nil)
        #expect(persistedConfiguration?.maxItems == 128)
        #expect(persistedConfiguration?.expirationInterval == nil)
    }
}
