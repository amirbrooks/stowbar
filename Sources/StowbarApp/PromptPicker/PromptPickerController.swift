import AppKit
import SwiftUI
import StowbarCore

/// Owns the picker panel. The panel takes keyboard focus without activating Stowbar,
/// so closing it puts the user straight back in the app they were using.
@MainActor
final class PromptPickerController: NSObject, NSWindowDelegate {
    private let store: ShelfStore
    private let copy: (StashItem) -> Void
    private var panel: PromptPickerPanel?

    init(store: ShelfStore, copy: @escaping (StashItem) -> Void) {
        self.store = store
        self.copy = copy
    }

    func toggle() {
        if panel == nil {
            show()
        } else {
            close()
        }
    }

    func show() {
        close()
        store.reload()

        let model = PromptPickerModel(
            store: store,
            onCopy: { [weak self] item in
                self?.close()
                self?.copy(item)
            },
            onClose: { [weak self] in self?.close() }
        )
        let panel = PromptPickerPanel(model: model)
        panel.delegate = self
        self.panel = panel
        position(panel)
        panel.makeKeyAndOrderFront(nil)
        panel.orderFrontRegardless()
    }

    func close() {
        guard let panel else {
            return
        }

        // Cleared first because ordering out resigns key and calls back into this method.
        self.panel = nil
        panel.orderOut(nil)
    }

    func windowDidResignKey(_ notification: Notification) {
        close()
    }

    private func position(_ panel: NSPanel) {
        let mouseLocation = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouseLocation, $0.frame, false) } ?? NSScreen.main
        guard let frame = screen?.visibleFrame else {
            panel.center()
            return
        }

        panel.setFrameOrigin(NSPoint(
            x: frame.midX - panel.frame.width / 2,
            y: max(frame.minY, frame.maxY - frame.height * 0.18 - panel.frame.height)
        ))
    }
}

final class PromptPickerPanel: NSPanel {
    private let model: PromptPickerModel

    init(model: PromptPickerModel) {
        self.model = model
        super.init(
            contentRect: NSRect(origin: .zero, size: PromptPickerView.size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        title = "Stowbar Prompt Picker"
        isFloatingPanel = true
        level = .floating
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isMovableByWindowBackground = true
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        contentView = NSHostingView(rootView: PromptPickerView(model: model))
    }

    override var canBecomeKey: Bool { true }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, handleKey(event) {
            return
        }
        super.sendEvent(event)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        handleKey(event) || super.performKeyEquivalent(with: event) || performEditingShortcut(event)
    }

    private func handleKey(_ event: NSEvent) -> Bool {
        // While an input method is composing, Return, Escape and arrows belong to it.
        if let editor = firstResponder as? NSTextView, editor.hasMarkedText() {
            return false
        }

        guard let command = PromptPickerCommand(
            keyCode: event.keyCode,
            characters: event.charactersIgnoringModifiers,
            modifierFlags: event.modifierFlags
        ) else {
            return false
        }
        model.perform(command)
        return true
    }

    /// Another app owns the menu bar while the picker is open, so the Edit menu can't be relied on.
    private func performEditingShortcut(_ event: NSEvent) -> Bool {
        let modifiers = event.modifierFlags.intersection([.command, .control, .option, .shift])
        let action: Selector
        switch (event.charactersIgnoringModifiers?.lowercased(), modifiers) {
        case ("x", .command):
            action = #selector(NSText.cut(_:))
        case ("c", .command):
            action = #selector(NSText.copy(_:))
        case ("v", .command):
            action = #selector(NSText.paste(_:))
        case ("a", .command):
            action = #selector(NSText.selectAll(_:))
        case ("z", .command):
            action = Selector(("undo:"))
        case ("z", [.command, .shift]):
            action = Selector(("redo:"))
        default:
            return false
        }
        return firstResponder?.tryToPerform(action, with: self) ?? false
    }
}
