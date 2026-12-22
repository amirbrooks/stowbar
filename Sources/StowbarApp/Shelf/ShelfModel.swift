import Accessibility
import Foundation
import Observation
import StowbarCore

/// What one shelf surface is showing and doing. The menu bar and the window each have their own,
/// over the same stored items.
@MainActor
@Observable
final class ShelfModel {
    struct Notice: Equatable {
        let id = UUID()
        let message: String
        var isError = false
        var deleted: [StashItem] = []
    }

    struct Editing {
        let itemID: StashItem.ID
        /// The item as it was when editing began, so an untouched draft never counts as a change.
        var original: StashDraft
        var draft: StashDraft
        var errorMessage: String?
    }

    let store: ShelfStore

    var query = ShelfListQuery() {
        didSet {
            if oldValue != query {
                highlightedID = nil
            }
            if oldValue.scope != query.scope {
                // Looking at a group saves into it, but only while it is showing.
                if case .group(let name) = query.scope {
                    destination = name
                } else {
                    destination = chosenDestination
                }
            }
        }
    }

    /// Where the composer saves to.
    private(set) var destination = StashItem.unsortedGroup
    private var chosenDestination = StashItem.unsortedGroup
    var composerText = ""
    var editing: Editing?

    private(set) var highlightedID: StashItem.ID?
    private(set) var copiedID: StashItem.ID?
    private(set) var notice: Notice?
    /// In the order they were picked, which is the order they are copied.
    private var selection: [StashItem.ID] = []

    @ObservationIgnored
    private let copier: StashCopier
    @ObservationIgnored
    private let stasher: ClipboardStasher
    @ObservationIgnored
    private var noticeTask: Task<Void, Never>?
    @ObservationIgnored
    private var copiedTask: Task<Void, Never>?

    init(store: ShelfStore, copier: StashCopier, stasher: ClipboardStasher) {
        self.store = store
        self.copier = copier
        self.stasher = stasher
    }

    var sections: [ShelfSection] { query.sections(of: store.items) }

    var groupNames: [String] { ShelfListQuery.groupNames(in: store.items) }

    /// The groups to offer in the composer, including a new one that has nothing in it yet.
    var destinationNames: [String] {
        groupNames.contains(destination) ? groupNames : [destination] + groupNames
    }

    var scopes: [ShelfScope] { [.all, .pinned] + groupNames.map(ShelfScope.group) }

    func count(in scope: ShelfScope) -> Int {
        store.items.count(where: scope.contains)
    }

    // MARK: Copying

    func copy(_ item: StashItem) {
        guard copier.copy(item.text, from: item.id) else {
            show(Notice(message: "Stowbar couldn’t copy that.", isError: true))
            return
        }

        AccessibilityNotification.Announcement("Copied.").post()
        copiedID = item.id
        copiedTask?.cancel()
        copiedTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            if !Task.isCancelled {
                self?.copiedID = nil
            }
        }
    }

    /// Items deleted or archived since they were picked drop out.
    var selectedItems: [StashItem] { selection.compactMap(store.item(withID:)) }

    func isSelected(_ item: StashItem) -> Bool { selection.contains(item.id) }

    func toggleSelection(_ item: StashItem) {
        if let index = selection.firstIndex(of: item.id) {
            selection.remove(at: index)
        } else {
            selection.append(item.id)
        }
    }

    func clearSelection() { selection = [] }

    func copySelection() {
        let items = selectedItems
        guard !items.isEmpty else {
            return
        }
        guard copier.copyTogether(items) else {
            show(Notice(message: "Stowbar couldn’t copy those.", isError: true))
            return
        }

        clearSelection()
        show(Notice(message: items.count == 1 ? "Copied." : "\(items.count) copied as one."))
    }

    // MARK: Keyboard

    func moveHighlight(by offset: Int) {
        let ids = sections.flatMap(\.items).map(\.id)
        guard !ids.isEmpty else {
            return
        }

        guard let highlightedID, let index = ids.firstIndex(of: highlightedID) else {
            highlightedID = offset > 0 ? ids.first : ids.last
            return
        }
        self.highlightedID = ids[min(max(index + offset, 0), ids.count - 1)]
    }

    /// Return in the search field. Without a highlight it copies the first match, but only when something was typed.
    func copyHighlighted() {
        let items = sections.flatMap(\.items)
        if let item = items.first(where: { $0.id == highlightedID }) {
            copy(item)
        } else if !query.searchText.allSatisfy(\.isWhitespace), let first = items.first {
            copy(first)
        }
    }

    /// Escape steps back one thing at a time. Returns false when there is nothing left to step back from.
    func cancel() -> Bool {
        if !query.searchText.isEmpty {
            query.searchText = ""
        } else if !selectedItems.isEmpty {
            clearSelection()
        } else if hasUnsavedEdit {
            revealEditedCard()
            // Keep a waiting Undo on screen rather than replace it.
            if notice?.deleted.isEmpty != false {
                show(Notice(message: "Save or cancel your edit first."))
            }
        } else if editing != nil {
            editing = nil
        } else {
            return false
        }
        return true
    }

    // MARK: Saving

    func stashClipboard(asPlainText: Bool = false) {
        let existing = Set(store.items.map(\.id))
        if let failure = stasher.stash(group: chosenGroup, asPlainText: asPlainText) {
            show(Notice(message: failure, isError: true))
        } else {
            didSave(existing: existing)
        }
    }

    func saveComposerText() {
        guard !composerText.allSatisfy(\.isWhitespace) else {
            return
        }

        let existing = Set(store.items.map(\.id))
        guard store.ingest(text: composerText, group: chosenGroup) else {
            show(Notice(message: store.storageErrorMessage ?? "Stowbar couldn’t save that.", isError: true))
            return
        }
        composerText = ""
        didSave(existing: existing)
    }

    /// Unsorted is the default, so it must not move text that is already filed somewhere.
    private var chosenGroup: String? {
        destination == StashItem.unsortedGroup ? nil : destination
    }

    private func didSave(existing: Set<StashItem.ID>) {
        query.searchText = ""
        if query.scope != .group(destination) {
            query.scope = .all
        }
        if let newest = store.items.first, existing.contains(newest.id) {
            show(Notice(message: "Already in \(newest.groupName). Moved to the top."))
        } else {
            show(Notice(message: "Saved to \(destination)."))
        }
    }

    // MARK: Changing items

    func move(_ item: StashItem, to group: String) {
        guard let name = existingName(for: group) else {
            return
        }

        store.move(item.id, toGroup: name)
        reportChange("Moved to \(name).")
    }

    func chooseDestination(_ group: String) {
        if let name = existingName(for: group) {
            chosenDestination = name
            destination = name
        }
    }

    /// Typing "research" when Research exists means that group, not a second one.
    private func existingName(for group: String) -> String? {
        guard let name = StashItem.normalizedGroup(group) else {
            return nil
        }
        return groupNames.first { $0.localizedCaseInsensitiveCompare(name) == .orderedSame } ?? name
    }

    func delete(_ item: StashItem) {
        store.delete(item.id)
        guard store.item(withID: item.id) == nil else {
            show(Notice(message: store.storageErrorMessage ?? "Stowbar couldn’t delete that.", isError: true))
            return
        }

        selection.removeAll { $0 == item.id }
        // Deleting several in a row keeps every one of them undoable.
        let deleted = (notice?.deleted ?? []) + [item]
        show(
            Notice(message: deleted.count == 1 ? "Deleted." : "\(deleted.count) deleted.", deleted: deleted),
            for: .seconds(8)
        )
    }

    func undoDelete() {
        guard let deleted = notice?.deleted, !deleted.isEmpty else {
            return
        }

        var failed: [StashItem] = []
        var failure = ""
        for item in deleted {
            do {
                try store.restore(item)
            } catch StashMutationError.duplicateText {
                // The same text was saved again since, so it is already back.
            } catch {
                failed.append(item)
                failure = error.localizedDescription
            }
        }
        show(failed.isEmpty
            ? Notice(message: "Restored.")
            : Notice(message: failure, isError: true, deleted: failed))
    }

    var cleanupCount: Int { store.items.count(where: { !$0.isProtectedFromCleanup }) }

    func deleteUnsorted() {
        guard let count = store.clearUnpinned() else {
            show(Notice(message: store.storageErrorMessage ?? "Stowbar couldn’t delete those items.", isError: true))
            return
        }
        show(Notice(message: "Deleted \(count) \(count == 1 ? "item" : "items")."))
    }

    /// Text typed into another card is saved first. If it can't be, that card stays open with the reason.
    func beginEditing(_ item: StashItem) {
        if hasUnsavedEdit {
            guard editing?.itemID != item.id else {
                return
            }
            // Once a save has been refused, only the Save button may try again.
            if editing?.errorMessage == nil {
                saveEditing()
            }
            guard editing == nil else {
                revealEditedCard()
                show(Notice(message: "Finish your other edit first.", isError: true))
                return
            }
        }
        let draft = StashDraft(item: item)
        editing = Editing(itemID: item.id, original: draft, draft: draft)
    }

    private var hasUnsavedEdit: Bool {
        guard let editing, store.item(withID: editing.itemID) != nil else {
            return false
        }
        return editing.draft != editing.original
    }

    /// Clears the search and scope when they are hiding the card being edited.
    private func revealEditedCard() {
        if !sections.flatMap(\.items).contains(where: { $0.id == editing?.itemID }) {
            query.searchText = ""
            query.scope = .all
        }
    }

    func saveEditing() {
        guard let editing else {
            return
        }

        guard editing.draft != editing.original else {
            self.editing = nil
            return
        }
        if let item = store.item(withID: editing.itemID), StashDraft(item: item) != editing.original {
            self.editing?.original = StashDraft(item: item)
            self.editing?.errorMessage = "This changed somewhere else while you were editing. Save again to replace it."
            return
        }

        do {
            try editing.draft.save(editing.itemID, in: store)
            self.editing = nil
        } catch {
            self.editing?.errorMessage = error.localizedDescription
        }
    }

    // MARK: Notices

    private func reportChange(_ message: String) {
        if let error = store.storageErrorMessage {
            show(Notice(message: error, isError: true))
        } else {
            show(Notice(message: message))
        }
    }

    private func show(_ notice: Notice, for duration: Duration = .seconds(3)) {
        self.notice = notice
        noticeTask?.cancel()
        noticeTask = Task { [weak self] in
            try? await Task.sleep(for: notice.isError ? .seconds(6) : duration)
            if !Task.isCancelled {
                self?.notice = nil
            }
        }
    }
}

struct StashDraft: Equatable {
    var text: String
    var title: String

    init(item: StashItem) {
        text = item.text
        title = item.title ?? ""
    }

    @MainActor
    func save(_ itemID: StashItem.ID, in store: ShelfStore) throws {
        // The editor doesn't show tags, so they stay as they are now.
        try store.updateDetails(itemID, text: text, title: title, tags: store.item(withID: itemID)?.tags ?? [])
    }
}
