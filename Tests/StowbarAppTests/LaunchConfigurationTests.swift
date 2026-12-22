import AppKit
import Testing
@testable import StowbarApp

struct LaunchConfigurationTests {
    @Test
    func defaultsToStandardModeWithoutFlags() {
        let configuration = LaunchConfiguration.parse(
            arguments: ["Stowbar"],
            environment: [:]
        )

        #expect(configuration.mode == .standard)
        #expect(configuration.activationPolicy == .accessory)
        #expect(configuration.screenshotOutputURL == nil)
    }

    @Test
    func enablesDemoModeFromFlag() {
        let configuration = LaunchConfiguration.parse(
            arguments: ["Stowbar", "--stowbar-demo-mode"],
            environment: [:]
        )

        #if DEBUG
        #expect(configuration.mode == .demo)
        #expect(configuration.usesDemoStore)
        #else
        #expect(configuration.mode == .standard)
        #endif
    }

    @Test
    func screenshotModeWinsOverDemoSignals() {
        let configuration = LaunchConfiguration.parse(
            arguments: ["Stowbar", "--stowbar-demo-mode", "--stowbar-screenshot-mode"],
            environment: [
                "STOWBAR_DEMO_MODE": "1",
            ]
        )

        #if DEBUG
        #expect(configuration.mode == .screenshot)
        #expect(configuration.usesStandaloneWindowScene)
        #expect(configuration.activationPolicy == .regular)
        #else
        #expect(configuration.mode == .standard)
        #endif
    }

    @Test
    func screenshotModeParsesPrivateCaptureOptions() {
        let configuration = LaunchConfiguration.parse(
            arguments: [
                "Stowbar",
                "--stowbar-screenshot-mode",
                "--stowbar-screenshot-output",
                "/tmp/stowbar-preview.png",
                "--stowbar-light-appearance",
            ],
            environment: [:]
        )

        #if DEBUG
        #expect(configuration.mode == .screenshot)
        #expect(configuration.screenshotOutputURL?.path == "/tmp/stowbar-preview.png")
        #expect(configuration.forcedAppearance == .aqua)
        #else
        #expect(configuration.mode == .standard)
        #expect(configuration.screenshotOutputURL == nil)
        #endif
    }
}
