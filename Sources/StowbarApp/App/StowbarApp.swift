import SwiftUI
import StowbarCore

@main
struct StowbarApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var appController: AppController

    init() {
        // Smart quotes, dashes and autocorrect silently change prompts and code. Applies to this app only.
        for key in [
            "NSAutomaticQuoteSubstitutionEnabled",
            "NSAutomaticDashSubstitutionEnabled",
            "NSAutomaticSpellingCorrectionEnabled"
        ] {
            UserDefaults.standard.set(false, forKey: key)
        }

        let launchConfiguration = LaunchConfiguration.current
        _appController = State(
            initialValue: AppController(
                store: Self.makeStore(for: launchConfiguration),
                launchConfiguration: launchConfiguration
            )
        )
    }

    var body: some Scene {
        MenuBarExtra {
            MenuBarShelfView(appController: appController)
        } label: {
            MenuBarLabel(appController: appController)
        }
        .menuBarExtraStyle(.window)
        .commands {
            StowbarCommands(appController: appController)
        }

        Settings {
            SettingsView(appController: appController)
        }

        Window("Stowbar Shelf", id: "shelf") {
            ShelfWindowView(appController: appController)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(ShelfWindowView.defaultSize)
    }

    @MainActor
    private static func makeStore(for launchConfiguration: LaunchConfiguration) -> ShelfStore {
        if launchConfiguration.usesDemoStore {
            return DemoShelfContent.makeStore()
        }

        do {
            return ShelfStore(service: try StashCommandService.live())
        } catch {
            return ShelfStore.unavailable(
                storageErrorMessage: "Stowbar could not open SQLite storage. Stashing is disabled until storage is available. \(error.localizedDescription)",
                configuration: (try? JSONStashConfigurationPersistence.live().load()) ?? .default
            )
        }
    }
}

/// Exists from launch, unlike the menu's content, so the Open Shelf shortcut works before the menu is first opened.
private struct MenuBarLabel: View {
    @Environment(\.dismissWindow) private var dismissWindow
    @Environment(\.openWindow) private var openWindow

    let appController: AppController

    var body: some View {
        Image(nsImage: StowbarMark.menuBarImage)
            .accessibilityLabel("Stowbar")
            .task {
                appController.shelfPanelController.installSceneActions(
                    presentWindow: { openWindow(id: "shelf") },
                    dismissWindow: { dismissWindow(id: "shelf") }
                )
            }
    }
}
