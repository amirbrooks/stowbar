import AppKit

@MainActor
final class ShelfPanelController {
    private let launchConfiguration: LaunchConfiguration
    private weak var window: NSWindow?
    private var presentWindow: (() -> Void)?
    private var dismissWindow: (() -> Void)?

    init(launchConfiguration: LaunchConfiguration) {
        self.launchConfiguration = launchConfiguration
    }

    func installSceneActions(
        presentWindow: @escaping () -> Void,
        dismissWindow: @escaping () -> Void
    ) {
        self.presentWindow = presentWindow
        self.dismissWindow = dismissWindow
    }

    /// SwiftUI calls this on every view update, so only a new window is set up. Doing it again would recentre it.
    func attach(window: NSWindow?) {
        guard window !== self.window else {
            return
        }

        self.window = window
        guard let window else {
            return
        }

        configure(window: window)
    }

    func show() {
        if let window {
            window.makeKeyAndOrderFront(nil)
            window.orderFrontRegardless()
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        presentWindow?()
    }

    func toggle() {
        if let window, window.isVisible {
            if let dismissWindow {
                dismissWindow()
            } else {
                window.orderOut(nil)
            }
            return
        }

        show()
    }

    private func configure(window: NSWindow) {
        window.title = "Stowbar"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.hidesOnDeactivate = false
        window.isMovableByWindowBackground = true

        if let appearanceName = launchConfiguration.forcedAppearance {
            window.appearance = NSAppearance(named: appearanceName)
        }

        if launchConfiguration.usesStandaloneWindowScene {
            window.level = .normal
            window.collectionBehavior = [.fullScreenAuxiliary]
            window.center()
            window.setContentSize(ShelfWindowView.defaultSize)
            window.standardWindowButton(.miniaturizeButton)?.isHidden = true
            window.standardWindowButton(.zoomButton)?.isHidden = true
            return
        }

        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        window.level = .floating
        window.center()
        window.setFrameAutosaveName("StowbarShelfWindow")
        // A size saved before the sidebar existed can be too narrow for it.
        if window.frame.width < ShelfWindowView.minimumSize.width || window.frame.height < ShelfWindowView.minimumSize.height {
            window.setContentSize(ShelfWindowView.defaultSize)
        }
    }
}
