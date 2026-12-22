import Foundation

@MainActor
protocol UpdaterDriver: AnyObject {
    var snapshot: UpdaterSnapshot { get }
    var onSnapshot: (UpdaterSnapshot) -> Void { get set }

    func start()
    func checkForUpdates()
    func setAutomaticallyChecksForUpdates(_ enabled: Bool)
    func setAutomaticallyDownloadsUpdates(_ enabled: Bool)
}

struct UpdaterSnapshot {
    var isAvailable: Bool
    var canCheckForUpdates: Bool
    var automaticallyChecksForUpdates: Bool
    var automaticallyDownloadsUpdates: Bool
    var isUpdateReadyToInstall: Bool
}
