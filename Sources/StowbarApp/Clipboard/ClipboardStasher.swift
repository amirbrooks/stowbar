import StowbarCore

/// The one place the app saves clipboard text to the shelf.
@MainActor
struct ClipboardStasher {
    let store: ShelfStore
    let pasteboard: PasteboardClient

    /// Returns why nothing was stashed, or nil when it worked.
    func stash(group: String? = nil, asPlainText: Bool = false) -> String? {
        switch pasteboard.read(asPlainText: asPlainText) {
        case .confidential:
            return "That looks like a password, so it wasn’t stashed."
        case .empty:
            return "There’s no text on the clipboard."
        case let .text(text):
            guard store.ingest(text: text, group: group) else {
                return store.storageErrorMessage ?? "Stowbar couldn’t stash that text."
            }
            return nil
        }
    }
}
