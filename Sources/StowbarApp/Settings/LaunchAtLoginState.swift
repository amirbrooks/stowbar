import Foundation
import Observation
import ServiceManagement

@MainActor
protocol LaunchAtLoginControlling: AnyObject {
    var status: SMAppService.Status { get }
    func register() throws
    func unregister() throws
    func openSystemSettingsLoginItems()
}

@MainActor
final class MainAppLaunchAtLoginController: LaunchAtLoginControlling {
    private let service: SMAppService

    init(service: SMAppService = .mainApp) {
        self.service = service
    }

    var status: SMAppService.Status {
        service.status
    }

    func register() throws {
        try service.register()
    }

    func unregister() throws {
        try service.unregister()
    }

    func openSystemSettingsLoginItems() {
        SMAppService.openSystemSettingsLoginItems()
    }
}

@MainActor
@Observable
final class LaunchAtLoginState {
    var isEnabled: Bool {
        didSet {
            guard !isApplyingStatus else { return }
            updateRegistration(desiredState: isEnabled)
        }
    }
    var requiresApproval: Bool
    var statusMessage: String?
    var errorMessage: String?

    @ObservationIgnored
    private let controller: any LaunchAtLoginControlling
    @ObservationIgnored
    private var isApplyingStatus = false

    init(controller: any LaunchAtLoginControlling = MainAppLaunchAtLoginController()) {
        self.controller = controller
        self.isEnabled = false
        self.requiresApproval = false
        self.statusMessage = nil
        self.errorMessage = nil

        reloadStatus()
    }

    func reloadStatus() {
        apply(status: controller.status, errorMessage: nil)
    }

    func openSystemSettings() {
        controller.openSystemSettingsLoginItems()
    }

    private func updateRegistration(desiredState: Bool) {
        do {
            if desiredState {
                try controller.register()
            } else {
                try controller.unregister()
            }

            apply(status: controller.status, errorMessage: nil)
        } catch {
            let status = controller.status
            if status == .requiresApproval {
                apply(status: status, errorMessage: nil)
                return
            }

            if desiredState && status == .enabled {
                apply(status: status, errorMessage: nil)
                return
            }

            if !desiredState && status == .notRegistered {
                apply(status: status, errorMessage: nil)
                return
            }

            apply(
                status: status,
                errorMessage: errorMessage(for: error, enabling: desiredState)
            )
        }
    }

    private func apply(status: SMAppService.Status, errorMessage: String?) {
        isApplyingStatus = true
        isEnabled = status == .enabled || status == .requiresApproval
        requiresApproval = status == .requiresApproval
        statusMessage = statusMessage(for: status)
        self.errorMessage = errorMessage
        isApplyingStatus = false
    }

    private func statusMessage(for status: SMAppService.Status) -> String? {
        switch status {
        case .enabled:
            return "Stowbar will open automatically when you log in."
        case .requiresApproval:
            return "macOS still needs approval before Stowbar can open automatically at login."
        case .notRegistered, .notFound:
            return nil
        @unknown default:
            return nil
        }
    }

    private func errorMessage(for error: Error, enabling: Bool) -> String {
        let nsError = error as NSError

        switch nsError.code {
        case Int(kSMErrorInvalidSignature):
            return "Launch at login is unavailable because this build is not signed in a way macOS accepts."
        case Int(kSMErrorLaunchDeniedByUser):
            return "macOS blocked launch at login. Approve Stowbar in System Settings > General > Login Items."
        default:
            let prefix = enabling
                ? "Couldn’t enable launch at login"
                : "Couldn’t disable launch at login"
            return "\(prefix): \(nsError.localizedDescription)"
        }
    }
}
