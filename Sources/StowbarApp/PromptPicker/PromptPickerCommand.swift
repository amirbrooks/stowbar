import AppKit
import Carbon.HIToolbox

/// Keys the picker handles itself. Everything else goes to the focused text field.
enum PromptPickerCommand: Equatable {
    case moveUp
    case moveDown
    case confirm
    case cancel
    case toggleScope
    case slot(Int)

    init?(keyCode: UInt16, characters: String?, modifierFlags: NSEvent.ModifierFlags) {
        let modifiers = modifierFlags.intersection([.command, .control, .option, .shift])

        switch (Int(keyCode), modifiers) {
        case (kVK_UpArrow, []):
            self = .moveUp
        case (kVK_DownArrow, []):
            self = .moveDown
        case (kVK_Return, []), (kVK_ANSI_KeypadEnter, []), (kVK_Return, .command), (kVK_ANSI_KeypadEnter, .command):
            self = .confirm
        case (kVK_Escape, []):
            self = .cancel
        default:
            guard modifiers == .command, let characters else {
                return nil
            }
            if characters.lowercased() == "e" {
                self = .toggleScope
            } else if let slot = Int(characters), (1...9).contains(slot) {
                self = .slot(slot)
            } else {
                return nil
            }
        }
    }
}
