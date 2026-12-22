import AppKit
import SwiftUI

/// The shelf's look: white, black, greys and one yellow. Yellow only marks what you copied or need to fill in.
/// Links and errors keep their own colours.
/// Panels are solid so whatever is behind them never muddles the text.
enum ShelfStyle {
    static let panel = color(light: 0xF3F3F3, dark: 0x1A1A1A)
    static let sidebar = color(light: 0xEAEAEA, dark: 0x141414)
    static let card = color(light: 0xFFFFFF, dark: 0x292929)
    static let secondaryText = color(light: 0x636363, dark: 0xADADAD)
    /// Main buttons, and the outline of a card that is picked.
    static let ink = color(light: 0x111111, dark: 0xF4F4F4)
    static let onInk = color(light: 0xFFFFFF, dark: 0x111111)
    static let hover = Color.primary.opacity(0.08)
    static let error = color(light: 0xB3261E, dark: 0xFF9C93)
    static let link = color(light: 0x1F62D6, dark: 0x8AB4FF)
    /// Always drawn with black text on it.
    static let badge = color(light: 0xFFD91A, dark: 0xFFD91A)
    static let onBadge = color(light: 0x111111, dark: 0x111111)
    static let blank = color(light: 0xFFE566, dark: 0x5A4C00)

    static let cardRadius: CGFloat = 10
    static let fieldHeight: CGFloat = 34

    private static func color(light: UInt32, dark: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let hex = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(
                srgbRed: CGFloat(hex >> 16 & 0xFF) / 255,
                green: CGFloat(hex >> 8 & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: 1
            )
        })
    }
}

/// The one filled button in each part of the shelf.
struct ShelfPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .fontWeight(.medium)
            .foregroundStyle(ShelfStyle.onInk)
            .padding(.horizontal, 12)
            .frame(height: 28)
            .background(ShelfStyle.ink, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.4)
            .contentShape(Rectangle())
    }
}

enum ShelfKeyboard {
    /// While an input method is composing, arrows, Return and Escape belong to it.
    @MainActor static var isComposing: Bool {
        (NSApp.keyWindow?.firstResponder as? NSTextView)?.hasMarkedText() == true
    }
}

extension View {
    func shelfCard(isHighlighted: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: ShelfStyle.cardRadius, style: .continuous)
        return background(ShelfStyle.card, in: shape)
            .overlay(shape.strokeBorder(ShelfStyle.ink, lineWidth: isHighlighted ? 2 : 0))
            .shadow(color: .black.opacity(0.06), radius: 1, y: 1)
    }
}
