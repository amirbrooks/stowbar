import AppKit
import Carbon.HIToolbox
import Foundation

enum ShortcutCaptureOutcome {
    case binding(ShortcutBinding)
    case clear
    case cancel
    case invalid(String)
}

enum ShortcutCapture {
    static func capture(from event: NSEvent) -> ShortcutCaptureOutcome {
        capture(
            keyCode: event.keyCode,
            charactersIgnoringModifiers: event.charactersIgnoringModifiers,
            modifierFlags: event.modifierFlags
        )
    }

    static func capture(
        keyCode: UInt16,
        charactersIgnoringModifiers: String?,
        modifierFlags: NSEvent.ModifierFlags
    ) -> ShortcutCaptureOutcome {
        let modifiers = ShortcutBinding.carbonModifiers(from: modifierFlags)

        if modifiers == 0, keyCode == UInt16(kVK_Escape) {
            return .cancel
        }

        if modifiers == 0, keyCode == UInt16(kVK_Delete) {
            return .clear
        }

        guard ShortcutBinding.requiresActionModifier(modifiers) else {
            return .invalid("Use Control or Option with another key so the shortcut stays out of normal typing and standard app shortcuts keep working.")
        }

        guard ShortcutBinding.isSafeGlobalHotKey(modifiers) else {
            return .invalid("Global shortcuts must include Control or Option so Stowbar does not override standard Command shortcuts like copy and paste.")
        }

        if let specialBinding = specialBinding(for: keyCode, modifiers: modifiers) {
            return .binding(specialBinding)
        }

        guard
            let characters = charactersIgnoringModifiers,
            characters.count == 1,
            let scalar = characters.unicodeScalars.first,
            !CharacterSet.controlCharacters.contains(scalar)
        else {
            return .invalid("That key is not supported yet. Try a letter, number, punctuation mark, space, return, tab, escape, delete, or a function key.")
        }

        let token = String(characters.lowercased())
        let display: String
        if CharacterSet.letters.contains(scalar) {
            display = token.uppercased()
        } else {
            display = String(characters)
        }

        return .binding(
            ShortcutBinding(
                keyCode: UInt32(keyCode),
                carbonModifiers: modifiers,
                keyDisplay: display,
                keyEquivalentToken: token
            )
        )
    }

    private static func specialBinding(for keyCode: UInt16, modifiers: UInt32) -> ShortcutBinding? {
        guard let key = ShortcutBinding.specialKey(forKeyCode: keyCode) else {
            return nil
        }

        return ShortcutBinding(
            keyCode: UInt32(key.keyCode),
            carbonModifiers: modifiers,
            keyDisplay: key.display,
            keyEquivalentToken: key.token
        )
    }
}
