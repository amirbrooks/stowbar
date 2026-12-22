import AppKit
import SwiftUI
import StowbarCore

@MainActor
final class FloatingNotePanelController {
    private var windows: [StashItem.ID: FloatingNoteWindow] = [:]

    func show(
        item: StashItem,
        store: ShelfStore,
        copier: StashCopier
    ) {
        if let window = windows[item.id] {
            window.panel.makeKeyAndOrderFront(nil)
            window.panel.orderFrontRegardless()
            return
        }

        let window = FloatingNoteWindow(
            itemID: item.id,
            store: store,
            copier: copier,
            onClose: { [weak self] itemID in
                self?.windows[itemID] = nil
                store.setFloating(itemID, isFloating: false)
            }
        )
        windows[item.id] = window
        if !item.isFloating {
            store.setFloating(item.id, isFloating: true)
        }
        window.panel.makeKeyAndOrderFront(nil)
        window.panel.orderFrontRegardless()
        NSApp.activate(ignoringOtherApps: true)
    }
}

@MainActor
private final class FloatingNoteWindow: NSObject, NSWindowDelegate {
    let itemID: StashItem.ID
    let panel: NSPanel
    private let onClose: (StashItem.ID) -> Void

    init(
        itemID: StashItem.ID,
        store: ShelfStore,
        copier: StashCopier,
        onClose: @escaping (StashItem.ID) -> Void
    ) {
        self.itemID = itemID
        self.onClose = onClose

        self.panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 360, height: 300),
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        super.init()

        panel.title = "Floating Stash"
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        panel.isMovableByWindowBackground = true
        panel.isReleasedWhenClosed = false
        panel.setFrameAutosaveName("StowbarFloatingNote-\(itemID.uuidString)")
        panel.contentView = NSHostingView(
            rootView: FloatingStashNoteView(
                itemID: itemID,
                store: store,
                copier: copier,
                close: { [weak panel] in panel?.close() }
            )
        )
        panel.delegate = self
        panel.center()
    }

    func windowWillClose(_ notification: Notification) {
        onClose(itemID)
    }
}
