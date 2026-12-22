import Foundation
import ServiceManagement
import Testing
@testable import StowbarApp

@MainActor
struct LaunchAtLoginStateTests {
    @Test
    func enabledStatusStartsAsEnabled() {
        let state = LaunchAtLoginState(
            controller: MockLaunchAtLoginController(status: .enabled)
        )

        #expect(state.isEnabled)
        #expect(state.requiresApproval == false)
        #expect(state.statusMessage == "Stowbar will open automatically when you log in.")
        #expect(state.errorMessage == nil)
    }

    @Test
    func enablingLaunchAtLoginHandlesApprovalRequiredState() {
        let controller = MockLaunchAtLoginController(status: .notRegistered)
        controller.statusAfterRegister = .requiresApproval
        controller.registerError = NSError(
            domain: "ServiceManagement",
            code: Int(kSMErrorLaunchDeniedByUser),
            userInfo: [NSLocalizedDescriptionKey: "Denied"]
        )

        let state = LaunchAtLoginState(controller: controller)
        state.isEnabled = true

        #expect(controller.registerCount == 1)
        #expect(state.isEnabled)
        #expect(state.requiresApproval)
        #expect(state.statusMessage == "macOS still needs approval before Stowbar can open automatically at login.")
        #expect(state.errorMessage == nil)
    }

    @Test
    func disablingLaunchAtLoginUnregistersService() {
        let controller = MockLaunchAtLoginController(status: .enabled)
        controller.statusAfterUnregister = .notRegistered

        let state = LaunchAtLoginState(controller: controller)
        state.isEnabled = false

        #expect(controller.unregisterCount == 1)
        #expect(state.isEnabled == false)
        #expect(state.requiresApproval == false)
        #expect(state.statusMessage == nil)
        #expect(state.errorMessage == nil)
    }

    @Test
    func invalidSignatureSurfacesFriendlyError() {
        let controller = MockLaunchAtLoginController(status: .notFound)
        controller.statusAfterRegister = .notFound
        controller.registerError = NSError(
            domain: "ServiceManagement",
            code: Int(kSMErrorInvalidSignature),
            userInfo: [NSLocalizedDescriptionKey: "Bad signature"]
        )

        let state = LaunchAtLoginState(controller: controller)
        state.isEnabled = true

        #expect(state.isEnabled == false)
        #expect(state.requiresApproval == false)
        #expect(state.errorMessage == "Launch at login is unavailable because this build is not signed in a way macOS accepts.")
    }

    @Test
    func openSystemSettingsDelegatesToController() {
        let controller = MockLaunchAtLoginController(status: .requiresApproval)
        let state = LaunchAtLoginState(controller: controller)

        state.openSystemSettings()

        #expect(controller.openSystemSettingsCount == 1)
    }

    @Test
    func reloadStatusPicksUpExternalApprovalChanges() {
        let controller = MockLaunchAtLoginController(status: .requiresApproval)
        let state = LaunchAtLoginState(controller: controller)

        controller.status = .enabled
        state.reloadStatus()

        #expect(state.isEnabled)
        #expect(state.requiresApproval == false)
        #expect(state.statusMessage == "Stowbar will open automatically when you log in.")
        #expect(state.errorMessage == nil)
    }
}

@MainActor
private final class MockLaunchAtLoginController: LaunchAtLoginControlling {
    var status: SMAppService.Status
    var registerError: Error?
    var unregisterError: Error?
    var statusAfterRegister: SMAppService.Status?
    var statusAfterUnregister: SMAppService.Status?

    private(set) var registerCount = 0
    private(set) var unregisterCount = 0
    private(set) var openSystemSettingsCount = 0

    init(status: SMAppService.Status) {
        self.status = status
    }

    func register() throws {
        registerCount += 1
        if let statusAfterRegister {
            status = statusAfterRegister
        }
        if let registerError {
            throw registerError
        }
    }

    func unregister() throws {
        unregisterCount += 1
        if let statusAfterUnregister {
            status = statusAfterUnregister
        }
        if let unregisterError {
            throw unregisterError
        }
    }

    func openSystemSettingsLoginItems() {
        openSystemSettingsCount += 1
    }
}
