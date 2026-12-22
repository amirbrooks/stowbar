import Foundation

#if canImport(Sparkle)
import Sparkle

@MainActor
final class SparkleUpdaterDriver: NSObject, UpdaterDriver {
    var onSnapshot: (UpdaterSnapshot) -> Void = { _ in }

    private var canCheckObservation: NSKeyValueObservation?
    private var isUpdateReadyToInstall = false

    private lazy var controller = SPUStandardUpdaterController(
        startingUpdater: false,
        updaterDelegate: self,
        userDriverDelegate: nil
    )

    var snapshot: UpdaterSnapshot {
        UpdaterSnapshot(
            isAvailable: true,
            canCheckForUpdates: controller.updater.canCheckForUpdates,
            automaticallyChecksForUpdates: controller.updater.automaticallyChecksForUpdates,
            automaticallyDownloadsUpdates: controller.updater.automaticallyDownloadsUpdates,
            isUpdateReadyToInstall: isUpdateReadyToInstall
        )
    }

    func start() {
        canCheckObservation = controller.updater.observe(\.canCheckForUpdates, options: [.initial, .new]) { [weak self] _, _ in
            Task { @MainActor in
                self?.publishSnapshot()
            }
        }
        controller.startUpdater()
        publishSnapshot()
    }

    func checkForUpdates() {
        controller.checkForUpdates(nil)
    }

    func setAutomaticallyChecksForUpdates(_ enabled: Bool) {
        controller.updater.automaticallyChecksForUpdates = enabled
        publishSnapshot()
    }

    func setAutomaticallyDownloadsUpdates(_ enabled: Bool) {
        controller.updater.automaticallyDownloadsUpdates = enabled
        publishSnapshot()
    }

    private func publishSnapshot() {
        onSnapshot(snapshot)
    }
}

extension SparkleUpdaterDriver: SPUUpdaterDelegate {
    func updater(_ updater: SPUUpdater, didDownloadUpdate item: SUAppcastItem) {
        isUpdateReadyToInstall = true
        publishSnapshot()
    }

    func updater(_ updater: SPUUpdater, failedToDownloadUpdate item: SUAppcastItem, error: Error) {
        isUpdateReadyToInstall = false
        publishSnapshot()
    }

    func userDidCancelDownload(_ updater: SPUUpdater) {
        isUpdateReadyToInstall = false
        publishSnapshot()
    }

    func updater(
        _ updater: SPUUpdater,
        userDidMake choice: SPUUserUpdateChoice,
        forUpdate updateItem: SUAppcastItem,
        state: SPUUserUpdateState
    ) {
        switch choice {
        case .install, .skip:
            isUpdateReadyToInstall = false
        case .dismiss:
            isUpdateReadyToInstall = (state.stage == .downloaded)
        @unknown default:
            isUpdateReadyToInstall = false
        }

        publishSnapshot()
    }
}
#endif
