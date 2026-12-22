import Carbon.HIToolbox
import Foundation
import Testing
@testable import StowbarApp

struct ShortcutManagerTests {
    @MainActor
    @Test
    func higherPriorityShortcutWinsConflicts() {
        let defaults = makeDefaults()
        let sharedBinding = ShortcutAction.quickOpen.definition.defaultBinding!
        let manager = ShortcutManager(store: ShortcutStore(defaults: defaults))

        manager.updateBinding(sharedBinding, for: .quickOpen)
        manager.updateBinding(sharedBinding, for: .stashClipboard)

        #expect(manager.warning(for: .quickOpen) == nil)
        #expect(manager.warning(for: .stashClipboard)?.contains("Open Shelf") == true)
        #expect(manager.menuShortcut(for: .quickOpen) == sharedBinding)
        #expect(manager.menuShortcut(for: .stashClipboard) == nil)
    }

    @MainActor
    @Test(arguments: [ShortcutAction.quickOpen, .stashClipboard])
    func pickerDefaultNeverTakesAKeyAlreadyInUse(_ action: ShortcutAction) {
        let manager = ShortcutManager(store: ShortcutStore(defaults: makeDefaults()))
        let pickerDefault = ShortcutAction.promptPicker.definition.defaultBinding!

        manager.updateBinding(pickerDefault, for: action)

        #expect(manager.menuShortcut(for: action) == pickerDefault)
        #expect(manager.menuShortcut(for: .promptPicker) == nil)
        #expect(manager.warning(for: .promptPicker) != nil)
    }

    @MainActor
    @Test
    func customShortcutBecomesMenuShortcutWhenSupported() {
        let defaults = makeDefaults()
        let manager = ShortcutManager(store: ShortcutStore(defaults: defaults))
        let binding = ShortcutBinding(
            keyCode: 0,
            carbonModifiers: UInt32(controlKey | cmdKey),
            keyDisplay: "A",
            keyEquivalentToken: "a"
        )

        manager.updateBinding(binding, for: .quickOpen)

        #expect(manager.menuShortcut(for: .quickOpen) == binding)
    }

    private func makeDefaults() -> UserDefaults {
        let suiteName = "ShortcutManagerTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }
}
