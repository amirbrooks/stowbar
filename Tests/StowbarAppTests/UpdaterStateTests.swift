import Foundation
import Testing
@testable import StowbarApp

@MainActor
struct UpdaterStateTests {
    @Test
    func injectedDriverStartsOnceAndAppliesSnapshots() {
        let driver = MockUpdaterDriver(
            snapshot: UpdaterSnapshot(
                isAvailable: true,
                canCheckForUpdates: true,
                automaticallyChecksForUpdates: true,
                automaticallyDownloadsUpdates: false,
                isUpdateReadyToInstall: false
            )
        )

        let state = UpdaterState(
            bundleConfigurationProvider: packagedBundleConfiguration,
            availabilityEvaluator: { _ in UpdaterAvailability(isAvailable: true, unavailableReason: nil) },
            driver: driver
        )

        #expect(state.isAvailable)
        #expect(state.canCheckForUpdates)
        #expect(state.automaticallyChecksForUpdates)
        #expect(state.automaticallyDownloadsUpdates == false)
        #expect(state.availabilityMessage == nil)
        #expect(driver.startCount == 1)

        state.automaticallyChecksForUpdates = false
        state.automaticallyDownloadsUpdates = true
        state.checkForUpdates()

        #expect(driver.automaticallyChecksValues == [false])
        #expect(driver.automaticallyDownloadsValues == [true])
        #expect(driver.checkForUpdatesCount == 1)

        driver.emit(
            UpdaterSnapshot(
                isAvailable: true,
                canCheckForUpdates: false,
                automaticallyChecksForUpdates: false,
                automaticallyDownloadsUpdates: true,
                isUpdateReadyToInstall: true
            )
        )

        #expect(state.canCheckForUpdates == false)
        #expect(state.automaticallyChecksForUpdates == false)
        #expect(state.automaticallyDownloadsUpdates)
        #expect(state.isUpdateReadyToInstall)
    }

    @Test
    func reloadConfigurationDoesNotRestartDriver() {
        let driver = MockUpdaterDriver(
            snapshot: UpdaterSnapshot(
                isAvailable: true,
                canCheckForUpdates: true,
                automaticallyChecksForUpdates: true,
                automaticallyDownloadsUpdates: false,
                isUpdateReadyToInstall: false
            )
        )
        let state = UpdaterState(
            bundleConfigurationProvider: packagedBundleConfiguration,
            availabilityEvaluator: { _ in UpdaterAvailability(isAvailable: true, unavailableReason: nil) },
            driver: driver
        )

        state.reloadConfiguration()

        #expect(driver.startCount == 1)
    }

    @Test
    func unavailableReasonWinsWhenBundleCannotUseUpdates() {
        let driver = MockUpdaterDriver(
            snapshot: UpdaterSnapshot(
                isAvailable: true,
                canCheckForUpdates: true,
                automaticallyChecksForUpdates: true,
                automaticallyDownloadsUpdates: false,
                isUpdateReadyToInstall: false
            )
        )

        let state = UpdaterState(
            bundleConfigurationProvider: {
                UpdaterBundleConfiguration(
                    bundleURL: URL(fileURLWithPath: "/tmp/stowbar"),
                    staticFeedURL: "https://github.com/amirbrooks/stowbar/releases/latest/download/appcast.xml",
                    publicEDKey: "public-key"
                )
            },
            driver: driver
        )

        #expect(state.isAvailable == false)
        #expect(state.availabilityMessage == "Updates are only available from the packaged app bundle.")
        #expect(driver.startCount == 0)
    }

    private func packagedBundleConfiguration() -> UpdaterBundleConfiguration {
        UpdaterBundleConfiguration(
            bundleURL: URL(fileURLWithPath: "/Applications/Stowbar.app"),
            staticFeedURL: "https://github.com/amirbrooks/stowbar/releases/latest/download/appcast.xml",
            publicEDKey: "public-key"
        )
    }
}

@MainActor
private final class MockUpdaterDriver: UpdaterDriver {
    var snapshot: UpdaterSnapshot
    var onSnapshot: (UpdaterSnapshot) -> Void = { _ in }

    private(set) var startCount = 0
    private(set) var checkForUpdatesCount = 0
    private(set) var automaticallyChecksValues: [Bool] = []
    private(set) var automaticallyDownloadsValues: [Bool] = []

    init(snapshot: UpdaterSnapshot) {
        self.snapshot = snapshot
    }

    func start() {
        startCount += 1
    }

    func checkForUpdates() {
        checkForUpdatesCount += 1
    }

    func setAutomaticallyChecksForUpdates(_ enabled: Bool) {
        automaticallyChecksValues.append(enabled)
        snapshot.automaticallyChecksForUpdates = enabled
    }

    func setAutomaticallyDownloadsUpdates(_ enabled: Bool) {
        automaticallyDownloadsValues.append(enabled)
        snapshot.automaticallyDownloadsUpdates = enabled
    }

    func emit(_ snapshot: UpdaterSnapshot) {
        self.snapshot = snapshot
        onSnapshot(snapshot)
    }
}
