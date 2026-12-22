import StowbarCore

/// The one place the app puts stash text on the clipboard, so every copy counts towards ranking.
@MainActor
struct StashCopier {
    let store: ShelfStore
    let pasteboard: PasteboardClient

    /// Returns whether the text is on the clipboard now.
    @discardableResult
    func copy(_ text: String, from itemIDs: StashItem.ID...) -> Bool {
        copy(text, from: itemIDs)
    }

    /// Copies several items as one text, with a blank line between them.
    @discardableResult
    func copyTogether(_ items: [StashItem]) -> Bool {
        copy(items.map(\.text).joined(separator: "\n\n"), from: items.map(\.id))
    }

    private func copy(_ text: String, from itemIDs: [StashItem.ID]) -> Bool {
        guard pasteboard.writeString(text) else {
            return false
        }

        for itemID in itemIDs {
            store.recordUse(itemID)
        }
        return true
    }
}
