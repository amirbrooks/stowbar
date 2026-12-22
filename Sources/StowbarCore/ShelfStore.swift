import Foundation
import Observation

@MainActor
@Observable
public final class ShelfStore {
    public private(set) var items: [StashItem]
    public private(set) var configuration: StashConfiguration
    public private(set) var storageErrorMessage: String?

    @ObservationIgnored
    private let service: StashCommandService?

    public var isStorageAvailable: Bool {
        service != nil
    }

    public convenience init(
        items: [StashItem] = [],
        configuration: StashConfiguration = .default,
        service: StashCommandService? = nil
    ) {
        self.init(
            items: items,
            configuration: configuration,
            service: service,
            storageErrorMessage: nil,
            allowInMemoryFallback: true
        )
    }

    public static func unavailable(
        storageErrorMessage: String,
        configuration: StashConfiguration = .default
    ) -> ShelfStore {
        ShelfStore(
            items: [],
            configuration: configuration,
            service: nil,
            storageErrorMessage: storageErrorMessage,
            allowInMemoryFallback: false
        )
    }

    private init(
        items: [StashItem],
        configuration: StashConfiguration,
        service: StashCommandService?,
        storageErrorMessage: String?,
        allowInMemoryFallback: Bool
    ) {
        // The service has the saved settings. Showing defaults instead would hide that items are set to expire.
        self.configuration = service?.configuration ?? configuration
        self.storageErrorMessage = storageErrorMessage

        if let service {
            self.service = service
        } else if allowInMemoryFallback {
            self.service = StashCommandService(
                configuration: configuration,
                repository: InMemoryStashRepository()
            )
        } else {
            self.service = nil
        }

        if let service = self.service {
            do {
                self.items = try service.list()
            } catch {
                self.items = items
                self.storageErrorMessage = error.localizedDescription
            }
        } else {
            self.items = items
        }
    }

    @discardableResult
    public func ingest(text: String, group: String? = nil, now: Date = .now) -> Bool {
        guard let service else {
            return false
        }

        do {
            guard try service.put(text: text, kind: group == StashItem.promptsGroup ? .prompt : nil, group: group, now: now) != nil else {
                return false
            }
            reload(now: now)
            return storageErrorMessage == nil
        } catch {
            storageErrorMessage = error.localizedDescription
            return false
        }
    }

    public func togglePin(_ itemID: StashItem.ID, now: Date = .now) {
        guard let service else {
            return
        }

        guard let item = item(withID: itemID) else {
            return
        }

        performMutation(now: now) {
            _ = try service.setPinned(!item.isPinned, itemID: itemID, now: now)
        }
    }

    /// Files an item under a group. Moving into Prompts makes it a prompt. Moving a prompt out leaves it one,
    /// so it stays in the picker and is still never cleaned up.
    public func move(_ itemID: StashItem.ID, toGroup group: String, now: Date = .now) {
        guard let service else {
            return
        }

        performMutation(now: now) {
            _ = try service.updateMetadata(
                itemID: itemID,
                kind: group == StashItem.promptsGroup ? .prompt : nil,
                group: group,
                now: now
            )
        }
    }

    public func assignPinSlot(_ itemID: StashItem.ID, slot: Int, now: Date = .now) {
        guard let service else {
            return
        }

        performMutation(now: now) {
            _ = try service.updateMetadata(itemID: itemID, pinSlot: slot, now: now)
        }
    }

    public func setFloating(_ itemID: StashItem.ID, isFloating: Bool, now: Date = .now) {
        guard let service else {
            return
        }

        performMutation(now: now) {
            _ = try service.updateMetadata(itemID: itemID, isFloating: isFloating, now: now)
        }
    }

    @discardableResult
    public func updateText(_ itemID: StashItem.ID, text: String, now: Date = .now) throws -> StashItem? {
        guard let service else {
            return nil
        }

        do {
            let item = try service.updateText(itemID: itemID, text: text, now: now)
            reload(now: now)
            guard let item else {
                throw StashMutationError.itemNotFound
            }
            return item
        } catch let error as StashMutationError {
            throw error
        } catch {
            storageErrorMessage = error.localizedDescription
            throw error
        }
    }

    /// Saves the text, title and tags from an editor. Throws before changing anything if the text is rejected.
    public func updateDetails(
        _ itemID: StashItem.ID,
        text: String,
        title: String,
        tags: [String],
        now: Date = .now
    ) throws {
        guard let service else {
            return
        }
        guard let current = item(withID: itemID) else {
            throw StashMutationError.itemNotFound
        }

        if text != current.text {
            try updateText(itemID, text: text, now: now)
        }

        let normalizedTitle = StashItem.normalizedTitle(title)
        let normalizedTags = StashItem.normalizedTags(tags)
        guard normalizedTitle != current.title || normalizedTags != current.tags else {
            return
        }

        let updated = try service.updateMetadata(
            itemID: itemID,
            title: normalizedTitle ?? "",
            tags: normalizedTags,
            now: now
        )
        reload(now: now)
        guard updated != nil else {
            throw StashMutationError.itemNotFound
        }
    }

    public func recordUse(_ itemID: StashItem.ID, now: Date = .now) {
        guard let service else {
            return
        }

        performMutation(now: now) {
            _ = try service.recordUse(itemID: itemID, now: now)
        }
    }

    public func delete(_ itemID: StashItem.ID) {
        guard let service else {
            return
        }

        performMutation {
            _ = try service.delete(itemID: itemID)
        }
    }

    /// Undoes `delete`. Throws when the same text has been saved again since.
    public func restore(_ item: StashItem, now: Date = .now) throws {
        guard let service else {
            throw StashMutationError.itemNotFound
        }

        try service.insert(item, now: now)
        reload(now: now)
    }

    @discardableResult
    public func clearUnpinned(now: Date = .now) -> Int? {
        guard let service else {
            return nil
        }

        do {
            let removedCount = try service.clearUnpinned(now: now)
            reload(now: now)
            return storageErrorMessage == nil ? removedCount : nil
        } catch {
            storageErrorMessage = error.localizedDescription
            return nil
        }
    }

    public func item(withID itemID: StashItem.ID) -> StashItem? {
        items.first(where: { $0.id == itemID })
    }

    public func reload(now: Date = .now) {
        guard let service else {
            return
        }

        do {
            items = try service.list(now: now)
            storageErrorMessage = nil
        } catch {
            storageErrorMessage = error.localizedDescription
        }
    }

    /// Deletes what has expired. Without this, a shelf nobody touches would keep its text past the chosen time.
    public func removeExpiredItems(now: Date = .now) {
        guard let service else {
            return
        }

        performMutation(now: now) {
            _ = try service.enforceRetention(now: now)
            try service.clearRemovedText()
        }
    }

    public func updateConfiguration(_ configuration: StashConfiguration, now: Date = .now) {
        self.configuration = configuration
        guard let service else {
            return
        }

        service.configuration = configuration
        performMutation(now: now) {
            _ = try service.enforceRetention(now: now)
        }
    }

    private func performMutation(now: Date = .now, _ mutation: () throws -> Void) {
        do {
            try mutation()
            reload(now: now)
        } catch {
            storageErrorMessage = error.localizedDescription
        }
    }
}
