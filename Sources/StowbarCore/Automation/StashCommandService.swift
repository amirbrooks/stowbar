import Foundation

public final class StashCommandService {
    public var configuration: StashConfiguration

    private let repository: any StashRepository
    private let notifier: any StashChangeNotifying

    public init(
        configuration: StashConfiguration = .default,
        repository: any StashRepository,
        notifier: any StashChangeNotifying = NoopStashChangeNotifier()
    ) {
        self.configuration = configuration
        self.repository = repository
        self.notifier = notifier
    }

    public static func live(
        configuration: StashConfiguration? = nil
    ) throws -> StashCommandService {
        let resolvedConfiguration: StashConfiguration
        if let configuration {
            resolvedConfiguration = configuration
        } else {
            resolvedConfiguration = try JSONStashConfigurationPersistence.live().load() ?? .default
        }

        return StashCommandService(
            configuration: resolvedConfiguration,
            repository: try SQLiteStashRepository.live(),
            notifier: DistributedStashChangeNotifier()
        )
    }

    public func list(now: Date = .now) throws -> [StashItem] {
        try repository.listItems()
    }

    public func get(_ itemID: StashItem.ID, now: Date = .now) throws -> StashItem? {
        try repository.item(withID: itemID)
    }

    public func listArchived(limit: Int? = nil) throws -> [ArchivedStashItem] {
        try repository.listArchivedItems(limit: limit)
    }

    public func getArchived(_ itemID: StashItem.ID) throws -> ArchivedStashItem? {
        try repository.archivedItem(withID: itemID)
    }

    @discardableResult
    public func put(
        text: String,
        pin: Bool = false,
        title: String? = nil,
        kind: StashItemKind? = nil,
        group: String? = nil,
        tags: [String]? = nil,
        now: Date = .now
    ) throws -> StashItem? {
        let text = StashRules.removingNULs(text)
        let normalizedText = StashRules.normalize(text, trimWhitespace: configuration.trimWhitespace)
        guard !normalizedText.isEmpty else {
            return nil
        }

        let item = try repository.upsert(
            text: StashRules.storedText(text, trimWhitespace: configuration.trimWhitespace),
            normalizedText: normalizedText,
            pin: pin,
            now: now
        )
        if title != nil || kind != nil || group != nil || tags != nil {
            _ = try repository.updateMetadata(
                itemID: item.id,
                title: title,
                kind: kind,
                group: group,
                tags: tags,
                pinSlot: nil,
                isFloating: nil,
                now: now
            )
        }

        let result = try pruneIfNeeded(now: now)
        notifier.postMutation()
        return result.keptItems.first(where: { $0.id == item.id })
    }

    @discardableResult
    public func setPinned(
        _ isPinned: Bool,
        itemID: StashItem.ID,
        now: Date = .now
    ) throws -> StashItem? {
        guard try repository.setPinned(isPinned, for: itemID, now: now) != nil else {
            return nil
        }

        let result = try pruneIfNeeded(now: now)
        notifier.postMutation()
        return result.keptItems.first(where: { $0.id == itemID })
    }

    @discardableResult
    public func updateText(
        itemID: StashItem.ID,
        text: String,
        now: Date = .now
    ) throws -> StashItem? {
        let text = StashRules.removingNULs(text)
        let normalizedText = StashRules.normalize(text, trimWhitespace: configuration.trimWhitespace)
        guard !normalizedText.isEmpty else {
            throw StashMutationError.emptyText
        }

        guard try repository.updateText(
            itemID: itemID,
            text: StashRules.storedText(text, trimWhitespace: configuration.trimWhitespace),
            normalizedText: normalizedText,
            now: now
        ) != nil else {
            return nil
        }

        let result = try pruneIfNeeded(now: now)
        notifier.postMutation()
        return result.keptItems.first(where: { $0.id == itemID })
    }

    @discardableResult
    public func updateMetadata(
        itemID: StashItem.ID,
        title: String? = nil,
        kind: StashItemKind? = nil,
        group: String? = nil,
        tags: [String]? = nil,
        pinSlot: Int? = nil,
        isFloating: Bool? = nil,
        now: Date = .now
    ) throws -> StashItem? {
        guard try repository.updateMetadata(
            itemID: itemID,
            title: title,
            kind: kind,
            group: group,
            tags: tags,
            pinSlot: pinSlot,
            isFloating: isFloating,
            now: now
        ) != nil else {
            return nil
        }

        let result = try pruneIfNeeded(now: now)
        notifier.postMutation()
        return result.keptItems.first(where: { $0.id == itemID })
    }

    @discardableResult
    public func recordUse(itemID: StashItem.ID, now: Date = .now) throws -> StashItem? {
        guard let item = try repository.recordUse(itemID: itemID, now: now) else {
            return nil
        }

        notifier.postMutation()
        return item
    }

    @discardableResult
    public func delete(itemID: StashItem.ID) throws -> Bool {
        let deleted = try repository.delete(itemID: itemID)
        if deleted {
            notifier.postMutation()
        }
        return deleted
    }

    /// Puts back an item that was just deleted. One that cleanup would take again straight away counts as new.
    public func insert(_ item: StashItem, now: Date = .now) throws {
        var item = item
        let items = (try repository.listItems() + [item]).sorted { $0.updatedAt > $1.updatedAt }
        if StashRules.prune(items: items, configuration: configuration, now: now).removedItemIDs.contains(item.id) {
            item.updatedAt = now
        }

        try repository.insert(
            item,
            normalizedText: StashRules.normalize(item.text, trimWhitespace: configuration.trimWhitespace)
        )
        notifier.postMutation()
    }

    @discardableResult
    public func clearUnpinned(now: Date = .now) throws -> Int {
        let removedCount = try repository.clearUnpinned()
        _ = try pruneIfNeeded(now: now)
        if removedCount > 0 {
            notifier.postMutation()
        }
        return removedCount
    }

    public func copyText(for itemID: StashItem.ID, now: Date = .now) throws -> String? {
        try get(itemID, now: now)?.text
    }

    @discardableResult
    public func restoreArchived(itemID: StashItem.ID, now: Date = .now) throws -> StashItem? {
        guard let item = try repository.restoreArchivedItem(itemID: itemID, now: now) else {
            return nil
        }

        _ = try pruneIfNeeded(now: now)
        notifier.postMutation()
        return item
    }

    @discardableResult
    public func deleteArchived(itemID: StashItem.ID) throws -> Bool {
        try repository.deleteArchivedItem(itemID: itemID)
    }

    @discardableResult
    public func clearArchive() throws -> Int {
        try repository.clearArchive()
    }

    public func health(now: Date = .now) throws -> StashHealth {
        let items = try repository.listItems()
        return StashHealth(
            itemCount: items.count,
            archivedItemCount: try repository.archivedItemCount(),
            storageKind: repository.storageKind,
            storagePath: repository.storagePath,
            mutationNotificationName: StashAutomation.mutationNotificationName.rawValue,
            maxUnpinnedItems: configuration.maxItems,
            expirationInterval: configuration.expirationInterval
        )
    }

    @discardableResult
    public func enforceRetention(now: Date = .now) throws -> StashPruneResult {
        let result = try pruneIfNeeded(now: now)
        if !result.removedItemIDs.isEmpty {
            notifier.postMutation()
        }
        return result
    }

    /// Finishes removing deleted text from disk, including any another process had to leave behind.
    public func clearRemovedText() throws {
        try repository.clearRemovedText()
    }

    private func pruneIfNeeded(now: Date) throws -> StashPruneResult {
        try repository.enforceRetention(configuration: configuration, now: now)
    }
}
