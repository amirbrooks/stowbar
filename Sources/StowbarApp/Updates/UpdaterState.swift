import Foundation
import Observation

@MainActor
@Observable
final class UpdaterState {
    var isAvailable: Bool
    var canCheckForUpdates: Bool
    var automaticallyChecksForUpdates: Bool {
        didSet {
            guard !isApplyingSnapshot else { return }
            driver?.setAutomaticallyChecksForUpdates(automaticallyChecksForUpdates)
        }
    }
    var automaticallyDownloadsUpdates: Bool {
        didSet {
            guard !isApplyingSnapshot else { return }
            driver?.setAutomaticallyDownloadsUpdates(automaticallyDownloadsUpdates)
        }
    }
    var isUpdateReadyToInstall: Bool
    var availabilityMessage: String?

    @ObservationIgnored
    private var driver: (any UpdaterDriver)?
    @ObservationIgnored
    private var hasStartedDriver: Bool
    @ObservationIgnored
    private let bundleConfigurationProvider: () -> UpdaterBundleConfiguration
    @ObservationIgnored
    private let availabilityEvaluator: (UpdaterBundleConfiguration) -> UpdaterAvailability
    @ObservationIgnored
    private let unavailableDriverReason: String
    @ObservationIgnored
    private var isApplyingSnapshot = false

    init(
        bundle: Bundle = .main,
        bundleConfigurationProvider: (() -> UpdaterBundleConfiguration)? = nil,
        availabilityEvaluator: @escaping (UpdaterBundleConfiguration) -> UpdaterAvailability = {
            UpdaterAvailability.evaluate(bundleConfiguration: $0)
        },
        driver: (any UpdaterDriver)? = nil,
        unavailableDriverReason: String = "Sparkle is not available in this build."
    ) {
        self.isAvailable = false
        self.canCheckForUpdates = false
        self.automaticallyChecksForUpdates = false
        self.automaticallyDownloadsUpdates = false
        self.isUpdateReadyToInstall = false
        self.availabilityMessage = nil
        self.bundleConfigurationProvider = bundleConfigurationProvider ?? { UpdaterBundleConfiguration(bundle: bundle) }
        self.availabilityEvaluator = availabilityEvaluator
        self.driver = driver
        self.hasStartedDriver = false
        self.unavailableDriverReason = unavailableDriverReason
        self.driver?.onSnapshot = { [weak self] snapshot in
            self?.apply(snapshot: snapshot)
        }
        reloadConfiguration()
    }

    func checkForUpdates() {
        driver?.checkForUpdates()
    }

    func reloadConfiguration() {
        let availability = availabilityEvaluator(bundleConfigurationProvider())

        guard availability.isAvailable else {
            applyUnavailable(reason: availability.unavailableReason)
            return
        }

        if driver == nil {
            driver = makeDriver()
        }

        guard let driver else {
            applyUnavailable(reason: unavailableDriverReason)
            return
        }

        if !hasStartedDriver {
            driver.start()
            hasStartedDriver = true
        }

        availabilityMessage = nil
        apply(snapshot: driver.snapshot)
    }

    private func makeDriver() -> (any UpdaterDriver)? {
        #if canImport(Sparkle)
        let sparkleDriver = SparkleUpdaterDriver()
        sparkleDriver.onSnapshot = { [weak self] snapshot in
            self?.apply(snapshot: snapshot)
        }
        return sparkleDriver
        #else
        return nil
        #endif
    }

    private func apply(snapshot: UpdaterSnapshot) {
        isApplyingSnapshot = true
        isAvailable = snapshot.isAvailable
        canCheckForUpdates = snapshot.canCheckForUpdates
        automaticallyChecksForUpdates = snapshot.automaticallyChecksForUpdates
        automaticallyDownloadsUpdates = snapshot.automaticallyDownloadsUpdates
        isUpdateReadyToInstall = snapshot.isUpdateReadyToInstall
        availabilityMessage = nil
        isApplyingSnapshot = false
    }

    private func applyUnavailable(reason: String?) {
        isApplyingSnapshot = true
        isAvailable = false
        canCheckForUpdates = false
        automaticallyChecksForUpdates = false
        automaticallyDownloadsUpdates = false
        isUpdateReadyToInstall = false
        availabilityMessage = reason
        isApplyingSnapshot = false
    }
}
