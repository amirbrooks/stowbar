import Foundation

public protocol StashRepository: Sendable {
    var storageKind: String { get }
    var storagePath: String? { get }

    func listItems() throws -> [StashItem]
    func item(withID itemID: StashItem.ID) throws -> StashItem?
    func listArchivedItems(limit: Int?) throws -> [ArchivedStashItem]
    func archivedItem(withID itemID: StashItem.ID) throws -> ArchivedStashItem?
    func archivedItemCount() throws -> Int

    @discardableResult
    func upsert(
        text: String,
        normalizedText: String,
        pin: Bool,
        now: Date
    ) throws -> StashItem

    @discardableResult
    func setPinned(
        _ isPinned: Bool,
        for itemID: StashItem.ID,
        now: Date
    ) throws -> StashItem?

    @discardableResult
    func updateText(
        itemID: StashItem.ID,
        text: String,
        normalizedText: String,
        now: Date
    ) throws -> StashItem?

    /// Nil arguments leave a field unchanged. An empty title or group clears it.
    @discardableResult
    func updateMetadata(
        itemID: StashItem.ID,
        title: String?,
        kind: StashItemKind?,
        group: String?,
        tags: [String]?,
        pinSlot: Int?,
        isFloating: Bool?,
        now: Date
    ) throws -> StashItem?

    /// Counts a copy without changing the item's edit date or its order.
    @discardableResult
    func recordUse(itemID: StashItem.ID, now: Date) throws -> StashItem?

    @discardableResult
    func delete(itemID: StashItem.ID) throws -> Bool

    @discardableResult
    func deleteArchivedItem(itemID: StashItem.ID) throws -> Bool

    @discardableResult
    func clearArchive() throws -> Int

    /// Puts back an item that was just deleted, exactly as it was.
    func insert(_ item: StashItem, normalizedText: String) throws

    /// Applies the expiry to the shelf and the archive, and the size limit to the shelf.
    @discardableResult
    func enforceRetention(configuration: StashConfiguration, now: Date) throws -> StashPruneResult

    @discardableResult
    func restoreArchivedItem(itemID: StashItem.ID, now: Date) throws -> StashItem?

    /// Clears deleted text that is still in the files on disk.
    func clearRemovedText() throws

    /// Removes every item that is not protected from cleanup.
    @discardableResult
    func clearUnpinned() throws -> Int
}
