import Foundation
import Carbon.HIToolbox
import Testing
@testable import StowbarApp

struct ShortcutStoreTests {
    @Test
    func loadsLegacyPresetValueIntoRecordedBinding() {
        let defaults = makeDefaults()
        let definition = ShortcutAction.quickOpen.definition
        defaults.set("controlOptionCommandS", forKey: definition.storageKey)
        let store = ShortcutStore(defaults: defaults)

        let binding = store.loadBinding(for: definition)

        #expect(binding?.displayLabel == "Control + Option + Command + S")
    }

    @Test
    func loadsDefaultBindingWhenNothingWasPersisted() {
        let defaults = makeDefaults()
        let definition = ShortcutAction.stashClipboard.definition
        let store = ShortcutStore(defaults: defaults)

        let binding = store.loadBinding(for: definition)

        #expect(binding == definition.defaultBinding)
    }

    @Test
    func persistsDisabledShortcutAsNilBinding() {
        let defaults = makeDefaults()
        let definition = ShortcutAction.stashClipboard.definition
        let store = ShortcutStore(defaults: defaults)

        store.persist(nil, for: definition)

        #expect(store.loadBinding(for: definition) == nil)
    }

    @Test
    func repairsUnsafePersistedCommandOnlyShortcutToDefaultBinding() throws {
        let defaults = makeDefaults()
        let definition = ShortcutAction.stashClipboard.definition
        let store = ShortcutStore(defaults: defaults)
        let unsafeBinding = ShortcutBinding(
            keyCode: UInt32(kVK_ANSI_C),
            carbonModifiers: UInt32(cmdKey),
            keyDisplay: "C",
            keyEquivalentToken: "c"
        )

        definition.persist(unsafeBinding, in: defaults)

        let loadedBinding = store.loadBinding(for: definition)

        #expect(loadedBinding == definition.defaultBinding)
        #expect(store.loadBinding(for: definition) == definition.defaultBinding)
    }

    private func makeDefaults() -> UserDefaults {
        let suiteName = "ShortcutStoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }
}
