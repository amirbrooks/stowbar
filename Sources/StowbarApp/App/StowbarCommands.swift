import SwiftUI

struct StowbarCommands: Commands {
    let appController: AppController

    var body: some Commands {
        CommandGroup(after: .appInfo) {
            Button("Check for Updates…") {
                appController.updater.checkForUpdates()
            }
            .disabled(!appController.updater.canCheckForUpdates)
        }

        CommandMenu("Stowbar") {
            if let shortcut = appController.shortcuts.menuShortcut(for: .quickOpen), let keyEquivalent = shortcut.keyEquivalent {
                Button("Show Shelf") {
                    appController.showShelfPanel()
                }
                .keyboardShortcut(
                    keyEquivalent,
                    modifiers: shortcut.eventModifiers
                )
            } else {
                Button("Show Shelf") {
                    appController.showShelfPanel()
                }
            }

            Button("Open Prompt Picker") {
                appController.promptPicker.show()
            }
            .applyShortcutIfAvailable(
                keyEquivalent: appController.shortcuts.menuShortcut(for: .promptPicker)?.keyEquivalent,
                modifiers: appController.shortcuts.menuShortcut(for: .promptPicker)?.eventModifiers ?? []
            )

            Button("Stash Clipboard") {
                appController.stashClipboardOrBeep()
            }
            .applyShortcutIfAvailable(
                keyEquivalent: appController.shortcuts.menuShortcut(for: .stashClipboard)?.keyEquivalent,
                modifiers: appController.shortcuts.menuShortcut(for: .stashClipboard)?.eventModifiers ?? []
            )
        }
    }
}

private extension View {
    @ViewBuilder
    func applyShortcutIfAvailable(
        keyEquivalent: KeyEquivalent?,
        modifiers: EventModifiers
    ) -> some View {
        if let keyEquivalent {
            keyboardShortcut(keyEquivalent, modifiers: modifiers)
        } else {
            self
        }
    }
}
