import AppKit
import Carbon.HIToolbox
import Testing
@testable import StowbarApp

struct ShortcutCaptureTests {
    @Test
    func escapeWithoutModifiersCancelsCapture() {
        let result = ShortcutCapture.capture(
            keyCode: UInt16(kVK_Escape),
            charactersIgnoringModifiers: nil,
            modifierFlags: []
        )

        guard case .cancel = result else {
            Issue.record("Expected escape without modifiers to cancel capture.")
            return
        }
    }

    @Test
    func deleteWithoutModifiersClearsBinding() {
        let result = ShortcutCapture.capture(
            keyCode: UInt16(kVK_Delete),
            charactersIgnoringModifiers: nil,
            modifierFlags: []
        )

        guard case .clear = result else {
            Issue.record("Expected delete without modifiers to clear the binding.")
            return
        }
    }

    @Test
    func typingKeyWithoutActionModifierIsRejected() {
        let result = ShortcutCapture.capture(
            keyCode: UInt16(kVK_ANSI_A),
            charactersIgnoringModifiers: "a",
            modifierFlags: [.shift]
        )

        guard case .invalid(let message) = result else {
            Issue.record("Expected a modifier-less typing key to be rejected.")
            return
        }

        #expect(message.contains("Control or Option"))
    }

    @Test
    func specialKeyUsesCanonicalBindingDescriptor() {
        let result = ShortcutCapture.capture(
            keyCode: UInt16(kVK_Return),
            charactersIgnoringModifiers: nil,
            modifierFlags: [.command, .option]
        )

        guard case .binding(let binding) = result else {
            Issue.record("Expected return with command to produce a binding.")
            return
        }

        #expect(binding.keyDisplay == "Return")
        #expect(binding.keyEquivalentToken == "return")
        #expect(binding.keyEquivalent == .return)
    }

    @Test
    func commandOnlyShortcutIsRejected() {
        let result = ShortcutCapture.capture(
            keyCode: UInt16(kVK_ANSI_C),
            charactersIgnoringModifiers: "c",
            modifierFlags: [.command]
        )

        guard case .invalid(let message) = result else {
            Issue.record("Expected command-only shortcut to be rejected.")
            return
        }

        #expect(message.contains("include Control or Option"))
    }

    @Test
    func letterKeyUppercasesDisplayAndLowercasesToken() {
        let result = ShortcutCapture.capture(
            keyCode: UInt16(kVK_ANSI_B),
            charactersIgnoringModifiers: "b",
            modifierFlags: [.command, .option]
        )

        guard case .binding(let binding) = result else {
            Issue.record("Expected letter key with modifiers to produce a binding.")
            return
        }

        #expect(binding.keyDisplay == "B")
        #expect(binding.keyEquivalentToken == "b")
        #expect(binding.displayLabel == "Option + Command + B")
    }
}
