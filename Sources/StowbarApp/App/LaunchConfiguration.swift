import AppKit
import Foundation

struct LaunchConfiguration: Equatable, Sendable {
    enum Mode: String, Equatable, Sendable {
        case standard
        case demo
        case screenshot
    }

    enum ScreenshotSurface: String, Equatable, Sendable {
        case shelf
        case menu
        case picker
    }

    let mode: Mode
    let screenshotOutputURL: URL?
    let screenshotUsesLightAppearance: Bool
    let screenshotSurface: ScreenshotSurface

    init(
        mode: Mode,
        screenshotOutputURL: URL? = nil,
        screenshotUsesLightAppearance: Bool = false,
        screenshotSurface: ScreenshotSurface = .shelf
    ) {
        self.mode = mode
        self.screenshotOutputURL = screenshotOutputURL
        self.screenshotUsesLightAppearance = screenshotUsesLightAppearance
        self.screenshotSurface = screenshotSurface
    }

    static var current: LaunchConfiguration {
        parse(
            arguments: ProcessInfo.processInfo.arguments,
            environment: ProcessInfo.processInfo.environment
        )
    }

    static func parse(arguments: [String], environment: [String: String]) -> LaunchConfiguration {
        #if DEBUG
        if hasFlag("--stowbar-screenshot-mode", arguments: arguments)
            || isEnabled(environment["STOWBAR_SCREENSHOT_MODE"]) {
            return LaunchConfiguration(
                mode: .screenshot,
                screenshotOutputURL: argumentValue(
                    for: "--stowbar-screenshot-output",
                    arguments: arguments
                ).map { URL(fileURLWithPath: $0) },
                screenshotUsesLightAppearance: hasFlag(
                    "--stowbar-light-appearance",
                    arguments: arguments
                ),
                screenshotSurface: argumentValue(
                    for: "--stowbar-screenshot-surface",
                    arguments: arguments
                ).flatMap(ScreenshotSurface.init) ?? .shelf
            )
        }

        if hasFlag("--stowbar-demo-mode", arguments: arguments)
            || isEnabled(environment["STOWBAR_DEMO_MODE"]) {
            return LaunchConfiguration(mode: .demo)
        }
        #endif

        return LaunchConfiguration(mode: .standard)
    }

    var usesDemoStore: Bool {
        mode != .standard
    }

    var usesStandaloneWindowScene: Bool {
        mode == .screenshot
    }

    var activationPolicy: NSApplication.ActivationPolicy {
        usesStandaloneWindowScene ? .regular : .accessory
    }

    var forcedAppearance: NSAppearance.Name? {
        guard usesStandaloneWindowScene else {
            return nil
        }

        return screenshotUsesLightAppearance ? .aqua : .darkAqua
    }

    private static func hasFlag(_ flag: String, arguments: [String]) -> Bool {
        arguments.contains(flag)
    }

    private static func argumentValue(for flag: String, arguments: [String]) -> String? {
        guard let flagIndex = arguments.firstIndex(of: flag) else {
            return nil
        }

        let valueIndex = arguments.index(after: flagIndex)
        guard valueIndex < arguments.endIndex else {
            return nil
        }

        let value = arguments[valueIndex].trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, !value.hasPrefix("--") else {
            return nil
        }

        return value
    }

    private static func isEnabled(_ value: String?) -> Bool {
        guard let normalized = value?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() else {
            return false
        }

        return ["1", "true", "yes", "on"].contains(normalized)
    }
}
