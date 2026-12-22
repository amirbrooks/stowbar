import Foundation
import Testing
@testable import StowbarApp

struct UpdaterAvailabilityTests {
    @Test
    func rejectsNonAppBundles() {
        let availability = UpdaterAvailability.evaluate(
            bundleConfiguration: configuration(bundleURL: URL(fileURLWithPath: "/tmp/stowbar"))
        ) { _ in true }

        #expect(availability.isAvailable == false)
        #expect(availability.unavailableReason == "Updates are only available from the packaged app bundle.")
    }

    @Test
    func rejectsUnsignedBundles() {
        let availability = UpdaterAvailability.evaluate(
            bundleConfiguration: configuration()
        ) { _ in false }

        #expect(availability.isAvailable == false)
        #expect(availability.unavailableReason == "Updates are enabled in signed Developer ID builds.")
    }

    @Test
    func requiresFeedURL() {
        let availability = UpdaterAvailability.evaluate(
            bundleConfiguration: configuration(staticFeedURL: nil)
        ) { _ in true }

        #expect(availability.isAvailable == false)
        #expect(availability.unavailableReason == "This build does not have an update feed configured yet.")
    }

    @Test
    func requiresPublicKey() {
        let availability = UpdaterAvailability.evaluate(
            bundleConfiguration: configuration(publicEDKey: nil)
        ) { _ in true }

        #expect(availability.isAvailable == false)
        #expect(availability.unavailableReason == "This build is missing the Sparkle public signing key.")
    }

    @Test
    func acceptsSignedBundleWithPublicFeedAndKey() {
        let availability = UpdaterAvailability.evaluate(
            bundleConfiguration: configuration()
        ) { _ in true }

        #expect(availability.isAvailable)
        #expect(availability.unavailableReason == nil)
    }

    private func configuration(
        bundleURL: URL = URL(fileURLWithPath: "/Applications/Stowbar.app"),
        staticFeedURL: String? = "https://github.com/amirbrooks/stowbar/releases/latest/download/appcast.xml",
        publicEDKey: String? = "public-key"
    ) -> UpdaterBundleConfiguration {
        UpdaterBundleConfiguration(
            bundleURL: bundleURL,
            staticFeedURL: staticFeedURL,
            publicEDKey: publicEDKey
        )
    }
}
