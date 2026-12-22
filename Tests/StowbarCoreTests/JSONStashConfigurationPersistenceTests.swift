import Foundation
import Testing
@testable import StowbarCore

struct JSONStashConfigurationPersistenceTests {
    @Test
    func loadReturnsNilWhenFileIsMissing() throws {
        let fileURL = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent(UUID().uuidString, isDirectory: false)
        let persistence = JSONStashConfigurationPersistence(fileURL: fileURL)

        #expect(try persistence.load() == nil)
    }

    @Test
    func saveAndLoadRoundTripsConfiguration() throws {
        let directoryURL = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        let fileURL = directoryURL.appendingPathComponent("stash-configuration.json", isDirectory: false)
        let persistence = JSONStashConfigurationPersistence(fileURL: fileURL)
        let configuration = StashConfiguration(
            maxItems: 64,
            trimWhitespace: true,
            expirationInterval: 60 * 60 * 24 * 7
        )

        try persistence.save(configuration)
        let loaded = try persistence.load()

        #expect(loaded == configuration)
    }

    @Test
    func loadWorksWhenPathContainsSpaces() throws {
        let directoryURL = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("Application Support", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        let persistence = JSONStashConfigurationPersistence(
            fileURL: directoryURL.appendingPathComponent("stowbar-configuration.json", isDirectory: false)
        )
        let configuration = StashConfiguration(maxItems: 250, trimWhitespace: true, expirationInterval: nil)

        try persistence.save(configuration)

        #expect(try persistence.load() == configuration)
    }
}
