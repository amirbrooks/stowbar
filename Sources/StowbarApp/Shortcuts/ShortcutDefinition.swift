import Carbon.HIToolbox
import Foundation

struct ShortcutDefinition {
    let action: ShortcutAction
    let title: String
    let storageKey: String
    let hotKeyID: UInt32
    let conflictPriority: Int
    let defaultBinding: ShortcutBinding?
    let suggestions: [ShortcutSuggestion]
    let helperText: String
    let customBindingNote: String
    let legacyBindings: [String: ShortcutBinding?]
}

enum ShortcutCatalog {
    static let quickOpen = ShortcutDefinition(
        action: .quickOpen,
        title: "Open Shelf",
        storageKey: "quickOpenShortcut",
        hotKeyID: 1,
        conflictPriority: 100,
        defaultBinding: binding(
            keyCode: UInt32(kVK_ANSI_V),
            carbonModifiers: UInt32(controlKey | optionKey | cmdKey),
            keyDisplay: "V",
            keyEquivalentToken: "v"
        ),
        suggestions: [
            ShortcutSuggestion(
                id: "quick-open-default",
                title: "Control + Option + Command + V",
                note: "Recommended. If it conflicts with another app, choose a different shortcut.",
                binding: binding(
                    keyCode: UInt32(kVK_ANSI_V),
                    carbonModifiers: UInt32(controlKey | optionKey | cmdKey),
                    keyDisplay: "V",
                    keyEquivalentToken: "v"
                )
            ),
            ShortcutSuggestion(
                id: "quick-open-s",
                title: "Control + Option + Command + S",
                note: "Use this if the V shortcut conflicts with another app.",
                binding: binding(
                    keyCode: UInt32(kVK_ANSI_S),
                    carbonModifiers: UInt32(controlKey | optionKey | cmdKey),
                    keyDisplay: "S",
                    keyEquivalentToken: "s"
                )
            ),
            ShortcutSuggestion(
                id: "quick-open-b",
                title: "Control + Option + Command + B",
                note: "Another option when your existing shortcuts use V or S.",
                binding: binding(
                    keyCode: UInt32(kVK_ANSI_B),
                    carbonModifiers: UInt32(controlKey | optionKey | cmdKey),
                    keyDisplay: "B",
                    keyEquivalentToken: "b"
                )
            ),
            ShortcutSuggestion(
                id: "quick-open-shift-v",
                title: "Control + Option + Shift + V",
                note: "Use this if you prefer a shortcut without the Command key.",
                binding: binding(
                    keyCode: UInt32(kVK_ANSI_V),
                    carbonModifiers: UInt32(controlKey | optionKey | shiftKey),
                    keyDisplay: "V",
                    keyEquivalentToken: "v"
                )
            ),
            ShortcutSuggestion(
                id: "quick-open-disabled",
                title: "Disabled",
                note: "Turns off the global quick-open hotkey. You can still open Stowbar from the menu bar.",
                binding: nil
            ),
        ],
        helperText: "Choose a shortcut that does not conflict with another app.",
        customBindingNote: "Custom shortcut. Include Control or Option so it does not override standard editing shortcuts.",
        legacyBindings: [
            "controlOptionCommandV": binding(
                keyCode: UInt32(kVK_ANSI_V),
                carbonModifiers: UInt32(controlKey | optionKey | cmdKey),
                keyDisplay: "V",
                keyEquivalentToken: "v"
            ),
            "controlOptionCommandS": binding(
                keyCode: UInt32(kVK_ANSI_S),
                carbonModifiers: UInt32(controlKey | optionKey | cmdKey),
                keyDisplay: "S",
                keyEquivalentToken: "s"
            ),
            "controlOptionCommandB": binding(
                keyCode: UInt32(kVK_ANSI_B),
                carbonModifiers: UInt32(controlKey | optionKey | cmdKey),
                keyDisplay: "B",
                keyEquivalentToken: "b"
            ),
            "controlOptionShiftV": binding(
                keyCode: UInt32(kVK_ANSI_V),
                carbonModifiers: UInt32(controlKey | optionKey | shiftKey),
                keyDisplay: "V",
                keyEquivalentToken: "v"
            ),
            "disabled": nil,
        ]
    )

    static let stashClipboard = ShortcutDefinition(
        action: .stashClipboard,
        title: "Stash Clipboard",
        storageKey: "stashClipboardShortcut",
        hotKeyID: 2,
        conflictPriority: 10,
        defaultBinding: binding(
            keyCode: UInt32(kVK_ANSI_C),
            carbonModifiers: UInt32(controlKey | optionKey | cmdKey),
            keyDisplay: "C",
            keyEquivalentToken: "c"
        ),
        suggestions: [
            ShortcutSuggestion(
                id: "stash-default",
                title: "Control + Option + Command + C",
                note: "Recommended. If it conflicts with another app, choose a different shortcut.",
                binding: binding(
                    keyCode: UInt32(kVK_ANSI_C),
                    carbonModifiers: UInt32(controlKey | optionKey | cmdKey),
                    keyDisplay: "C",
                    keyEquivalentToken: "c"
                )
            ),
            ShortcutSuggestion(
                id: "stash-d",
                title: "Control + Option + Command + D",
                note: "Use this if the C shortcut conflicts with another app.",
                binding: binding(
                    keyCode: UInt32(kVK_ANSI_D),
                    carbonModifiers: UInt32(controlKey | optionKey | cmdKey),
                    keyDisplay: "D",
                    keyEquivalentToken: "d"
                )
            ),
            ShortcutSuggestion(
                id: "stash-shift-c",
                title: "Control + Option + Shift + C",
                note: "Use this if you prefer a shortcut without the Command key.",
                binding: binding(
                    keyCode: UInt32(kVK_ANSI_C),
                    carbonModifiers: UInt32(controlKey | optionKey | shiftKey),
                    keyDisplay: "C",
                    keyEquivalentToken: "c"
                )
            ),
            ShortcutSuggestion(
                id: "stash-disabled",
                title: "Disabled",
                note: "Turns off the global stash hotkey. You can still stash from the menu bar or command menu.",
                binding: nil
            ),
        ],
        helperText: "Stashes the current clipboard without opening Stowbar.",
        customBindingNote: "Custom shortcut. Include Control or Option so it does not override standard editing shortcuts.",
        legacyBindings: [
            "controlOptionCommandC": binding(
                keyCode: UInt32(kVK_ANSI_C),
                carbonModifiers: UInt32(controlKey | optionKey | cmdKey),
                keyDisplay: "C",
                keyEquivalentToken: "c"
            ),
            "controlOptionCommandD": binding(
                keyCode: UInt32(kVK_ANSI_D),
                carbonModifiers: UInt32(controlKey | optionKey | cmdKey),
                keyDisplay: "D",
                keyEquivalentToken: "d"
            ),
            "controlOptionShiftC": binding(
                keyCode: UInt32(kVK_ANSI_C),
                carbonModifiers: UInt32(controlKey | optionKey | shiftKey),
                keyDisplay: "C",
                keyEquivalentToken: "c"
            ),
            "disabled": nil,
        ]
    )

    static let promptPicker = ShortcutDefinition(
        action: .promptPicker,
        title: "Open Prompt Picker",
        storageKey: "promptPickerShortcut",
        hotKeyID: 3,
        // Lowest, so its default never takes a key someone already chose for another action.
        conflictPriority: 5,
        defaultBinding: binding(
            keyCode: UInt32(kVK_ANSI_P),
            carbonModifiers: UInt32(controlKey | optionKey | cmdKey),
            keyDisplay: "P",
            keyEquivalentToken: "p"
        ),
        suggestions: [
            ShortcutSuggestion(
                id: "picker-default",
                title: "Control + Option + Command + P",
                note: "Recommended. If it conflicts with another app, choose a different shortcut.",
                binding: binding(
                    keyCode: UInt32(kVK_ANSI_P),
                    carbonModifiers: UInt32(controlKey | optionKey | cmdKey),
                    keyDisplay: "P",
                    keyEquivalentToken: "p"
                )
            ),
            ShortcutSuggestion(
                id: "picker-k",
                title: "Control + Option + Command + K",
                note: "Use this if the P shortcut conflicts with another app.",
                binding: binding(
                    keyCode: UInt32(kVK_ANSI_K),
                    carbonModifiers: UInt32(controlKey | optionKey | cmdKey),
                    keyDisplay: "K",
                    keyEquivalentToken: "k"
                )
            ),
            ShortcutSuggestion(
                id: "picker-shift-p",
                title: "Control + Option + Shift + P",
                note: "Use this if you prefer a shortcut without the Command key.",
                binding: binding(
                    keyCode: UInt32(kVK_ANSI_P),
                    carbonModifiers: UInt32(controlKey | optionKey | shiftKey),
                    keyDisplay: "P",
                    keyEquivalentToken: "p"
                )
            ),
            ShortcutSuggestion(
                id: "picker-disabled",
                title: "Disabled",
                note: "Turns off the global prompt picker hotkey. You can still open it from the menu bar.",
                binding: nil
            ),
        ],
        helperText: "Finds a prompt and copies it without leaving your current app.",
        customBindingNote: "Custom shortcut. Include Control or Option so it does not override standard editing shortcuts.",
        legacyBindings: [:]
    )

    static var allDefinitions: [ShortcutDefinition] {
        ShortcutAction.allCases.map(\.definition)
    }

    static func definition(for action: ShortcutAction) -> ShortcutDefinition {
        action.definition
    }

    private static func binding(
        keyCode: UInt32,
        carbonModifiers: UInt32,
        keyDisplay: String,
        keyEquivalentToken: String?
    ) -> ShortcutBinding {
        ShortcutBinding(
            keyCode: keyCode,
            carbonModifiers: carbonModifiers,
            keyDisplay: keyDisplay,
            keyEquivalentToken: keyEquivalentToken
        )
    }
}

extension ShortcutDefinition {
    func loadBinding(from defaults: UserDefaults) -> ShortcutBinding? {
        if
            let data = defaults.data(forKey: storageKey),
            let persisted = try? JSONDecoder().decode(PersistedShortcutBinding.self, from: data)
        {
            return persisted.binding
        }

        if let rawValue = defaults.object(forKey: storageKey) as? String {
            return legacyBindings[rawValue] ?? defaultBinding
        }

        return defaultBinding
    }

    func persist(_ binding: ShortcutBinding?, in defaults: UserDefaults) {
        let persisted = PersistedShortcutBinding(binding: binding)
        guard let data = try? JSONEncoder().encode(persisted) else {
            return
        }

        defaults.set(data, forKey: storageKey)
    }
}

private struct PersistedShortcutBinding: Codable {
    let binding: ShortcutBinding?
}
