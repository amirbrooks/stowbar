import Observation
import SwiftUI

struct SettingsView: View {
    private static let supportURL = URL(string: "https://github.com/sponsors/amirbrooks")!

    @Bindable var appController: AppController

    var body: some View {
        Form {
            ShelfStorageSettingsSection(shelfSettings: appController.shelfSettings)

            Section("Shortcuts") {
                ShortcutSettingsSection(
                    shortcutManager: appController.shortcuts,
                    action: .promptPicker,
                    warning: appController.shortcuts.warning(for: .promptPicker)
                )

                ShortcutSettingsSection(
                    shortcutManager: appController.shortcuts,
                    action: .quickOpen,
                    warning: appController.shortcuts.warning(for: .quickOpen)
                )

                ShortcutSettingsSection(
                    shortcutManager: appController.shortcuts,
                    action: .stashClipboard,
                    warning: appController.shortcuts.warning(for: .stashClipboard)
                )
            }

            LaunchAtLoginSettingsSection(launchAtLogin: appController.launchAtLogin)
            UpdateSettingsSection(updater: appController.updater)

            Section("About") {
                Text(AppVersionInfo().displayText)
                    .foregroundStyle(.secondary)
                Link("Support Stowbar", destination: Self.supportURL)
            }
        }
        .formStyle(.grouped)
        .padding(20)
        .frame(width: 520)
    }
}
