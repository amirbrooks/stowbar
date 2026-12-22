import AppKit
import Carbon.HIToolbox
import SwiftUI

struct ShortcutBinding: Codable, Hashable, Sendable {
    let keyCode: UInt32
    let carbonModifiers: UInt32
    let keyDisplay: String
    let keyEquivalentToken: String?

    var keyEquivalent: KeyEquivalent? {
        guard let keyEquivalentToken else {
            return nil
        }

        if let specialKey = ShortcutBinding.specialKey(forToken: keyEquivalentToken) {
            return specialKey.keyEquivalent
        }

        guard keyEquivalentToken.count == 1, let character = keyEquivalentToken.first else {
            return nil
        }
        return KeyEquivalent(character)
    }

    var eventModifiers: SwiftUI.EventModifiers {
        ShortcutBinding.eventModifiers(from: carbonModifiers)
    }

    var displayLabel: String {
        let modifiers = ShortcutBinding.modifierLabels(for: carbonModifiers)
        return (modifiers + [keyDisplay]).joined(separator: " + ")
    }

    var registrationKey: String {
        "\(keyCode):\(carbonModifiers)"
    }

    static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        let filtered = flags.intersection(.deviceIndependentFlagsMask)
        var modifiers: UInt32 = 0

        if filtered.contains(.control) {
            modifiers |= UInt32(controlKey)
        }
        if filtered.contains(.option) {
            modifiers |= UInt32(optionKey)
        }
        if filtered.contains(.shift) {
            modifiers |= UInt32(shiftKey)
        }
        if filtered.contains(.command) {
            modifiers |= UInt32(cmdKey)
        }

        return modifiers
    }

    static func eventModifiers(from carbonModifiers: UInt32) -> SwiftUI.EventModifiers {
        var modifiers: SwiftUI.EventModifiers = []

        if carbonModifiers & UInt32(controlKey) != 0 {
            modifiers.insert(.control)
        }
        if carbonModifiers & UInt32(optionKey) != 0 {
            modifiers.insert(.option)
        }
        if carbonModifiers & UInt32(shiftKey) != 0 {
            modifiers.insert(.shift)
        }
        if carbonModifiers & UInt32(cmdKey) != 0 {
            modifiers.insert(.command)
        }

        return modifiers
    }

    static func modifierLabels(for carbonModifiers: UInt32) -> [String] {
        var labels: [String] = []

        if carbonModifiers & UInt32(controlKey) != 0 {
            labels.append("Control")
        }
        if carbonModifiers & UInt32(optionKey) != 0 {
            labels.append("Option")
        }
        if carbonModifiers & UInt32(shiftKey) != 0 {
            labels.append("Shift")
        }
        if carbonModifiers & UInt32(cmdKey) != 0 {
            labels.append("Command")
        }

        return labels
    }

    static func requiresActionModifier(_ carbonModifiers: UInt32) -> Bool {
        carbonModifiers & UInt32(controlKey | optionKey | cmdKey) != 0
    }

    static func isSafeGlobalHotKey(_ carbonModifiers: UInt32) -> Bool {
        carbonModifiers & UInt32(controlKey | optionKey) != 0
    }

    static func specialKey(forKeyCode keyCode: UInt16) -> SpecialKeyDescriptor? {
        specialKeysByCode[keyCode]
    }

    static func specialKey(forToken token: String) -> SpecialKeyDescriptor? {
        specialKeysByToken[token]
    }

    struct SpecialKeyDescriptor: Hashable, Sendable {
        let keyCode: UInt16
        let display: String
        let token: String?
        let keyEquivalent: KeyEquivalent?
    }

    private static let specialKeys: [SpecialKeyDescriptor] = [
        SpecialKeyDescriptor(keyCode: UInt16(kVK_Space), display: "Space", token: "space", keyEquivalent: .space),
        SpecialKeyDescriptor(keyCode: UInt16(kVK_Return), display: "Return", token: "return", keyEquivalent: .return),
        SpecialKeyDescriptor(keyCode: UInt16(kVK_Tab), display: "Tab", token: "tab", keyEquivalent: .tab),
        SpecialKeyDescriptor(keyCode: UInt16(kVK_Escape), display: "Escape", token: "escape", keyEquivalent: .escape),
        SpecialKeyDescriptor(keyCode: UInt16(kVK_Delete), display: "Delete", token: nil, keyEquivalent: nil),
        SpecialKeyDescriptor(keyCode: UInt16(kVK_F1), display: "F1", token: nil, keyEquivalent: nil),
        SpecialKeyDescriptor(keyCode: UInt16(kVK_F2), display: "F2", token: nil, keyEquivalent: nil),
        SpecialKeyDescriptor(keyCode: UInt16(kVK_F3), display: "F3", token: nil, keyEquivalent: nil),
        SpecialKeyDescriptor(keyCode: UInt16(kVK_F4), display: "F4", token: nil, keyEquivalent: nil),
        SpecialKeyDescriptor(keyCode: UInt16(kVK_F5), display: "F5", token: nil, keyEquivalent: nil),
        SpecialKeyDescriptor(keyCode: UInt16(kVK_F6), display: "F6", token: nil, keyEquivalent: nil),
        SpecialKeyDescriptor(keyCode: UInt16(kVK_F7), display: "F7", token: nil, keyEquivalent: nil),
        SpecialKeyDescriptor(keyCode: UInt16(kVK_F8), display: "F8", token: nil, keyEquivalent: nil),
        SpecialKeyDescriptor(keyCode: UInt16(kVK_F9), display: "F9", token: nil, keyEquivalent: nil),
        SpecialKeyDescriptor(keyCode: UInt16(kVK_F10), display: "F10", token: nil, keyEquivalent: nil),
        SpecialKeyDescriptor(keyCode: UInt16(kVK_F11), display: "F11", token: nil, keyEquivalent: nil),
        SpecialKeyDescriptor(keyCode: UInt16(kVK_F12), display: "F12", token: nil, keyEquivalent: nil),
    ]

    private static let specialKeysByCode = Dictionary(uniqueKeysWithValues: specialKeys.map { ($0.keyCode, $0) })
    private static let specialKeysByToken = Dictionary(
        uniqueKeysWithValues: specialKeys.compactMap { descriptor in
            descriptor.token.map { ($0, descriptor) }
        }
    )
}
