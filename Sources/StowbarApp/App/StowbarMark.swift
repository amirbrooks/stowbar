import AppKit

/// The Stowbar mark: a square on a bar. The same shape as the app icon.
@MainActor
enum StowbarMark {
    /// A template, so macOS colours it for the menu bar.
    static let menuBarImage: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true, drawingHandler: draw)
        image.isTemplate = true
        return image
    }()

    /// Drawn on demand so it is sharp on every display. AppKit may ask for it on any thread.
    nonisolated private static func draw(in rect: NSRect) -> Bool {
        NSColor.black.setFill()
        NSBezierPath(roundedRect: NSRect(x: 2, y: 3.5, width: 6.5, height: 6.5), xRadius: 1.4, yRadius: 1.4).fill()
        NSBezierPath(roundedRect: NSRect(x: 2, y: 12, width: 14, height: 2.5), xRadius: 1, yRadius: 1).fill()
        return true
    }
}
