import Foundation

// NSLock serializes all mutable access to the in-memory shelf state.
public final class InMemoryStashRepository: StashRepository, @unchecked Sendable {
    public let storageKind = "memory"
    public let storagePath: String? = nil

    private let lock = NSLock()
    private var items: [StashItem]
    private var normalizedTexts: [StashItem.ID: String]
    private var archivedItems: [ArchivedStashItem]

    public init(
        items: [StashItem] = [],
        archivedItems: [ArchivedStashItem] = [],
        normalizedTexts: [StashItem.ID: String]? = nil
    ) {
        self.items = items.sorted(by: Self.sort)
        self.normalizedTexts = normalizedTexts ?? Dictionary(
            uniqueKeysWithValues: items.map {
                ($0.id, StashRules.normalize($0.text, trimWhitespace: true))
            }
        )
        self.archivedItems = archivedItems.sorted(by: Self.archiveSort)
    }

    public func listItems() throws -> [StashItem] {
        lock.lock()
        defer { lock.unlock() }
        return items
    }

    public func item(withID itemID: StashItem.ID) throws -> StashItem? {
        lock.lock()
        defer { lock.unlock() }
        return items.first(where: { $0.id == itemID })
    }

    public func listArchivedItems(limit: Int? = nil) throws -> [ArchivedStashItem] {
        lock.lock()
        defer { lock.unlock() }
        guard let limit else {
            return archivedItems
        }

        return Array(archivedItems.prefix(max(limit, 0)))
    }

    public func archivedItem(withID itemID: StashItem.ID) throws -> ArchivedStashItem? {
        lock.lock()
        defer { lock.unlock() }
        return archivedItems.first(where: { $0.id == itemID })
    }

    public func archivedItemCount() throws -> Int {
        lock.lock()
        defer { lock.unlock() }
        return archivedItems.count
    }

    public func upsert(
        text: String,
        normalizedText: String,
        pin: Bool,
        now: Date
    ) throws -> StashItem {
        lock.lock()
        defer { lock.unlock() }

        if let index = items.firstIndex(where: { normalizedTexts[$0.id] == normalizedText }) {
            var item = items.remove(at: index)
            item.text = text
            item.isPinned = item.isPinned || pin
            item.updatedAt = now
            normalizedTexts[item.id] = normalizedText
            items.insert(item, at: 0)
            return item
        }

        let item = StashItem(
            text: text,
            isPinned: pin,
            createdAt: now,
            updatedAt: now
        )
        normalizedTexts[item.id] = normalizedText
        items.insert(item, at: 0)
        return item
    }

    public func setPinned(
        _ isPinned: Bool,
        for itemID: StashItem.ID,
        now: Date
    ) throws -> StashItem? {
        lock.lock()
        defer { lock.unlock() }

        guard let index = items.firstIndex(where: { $0.id == itemID }) else {
            return nil
        }

        items[index].isPinned = isPinned
        if !isPinned {
            items[index].pinSlot = nil
        }
        items[index].updatedAt = now
        items.sort(by: Self.sort)
        return items.first(where: { $0.id == itemID })
    }

    public func updateText(
        itemID: StashItem.ID,
        text: String,
        normalizedText: String,
        now: Date
    ) throws -> StashItem? {
        lock.lock()
        defer { lock.unlock() }

        guard let index = items.firstIndex(where: { $0.id == itemID }) else {
            return nil
        }

        if let duplicate = items.first(where: { $0.id != itemID && normalizedTexts[$0.id] == normalizedText }) {
            throw StashMutationError.duplicateText(existingID: duplicate.id)
        }

        items[index].text = text
        items[index].updatedAt = now
        normalizedTexts[itemID] = normalizedText
        items.sort(by: Self.sort)
        return items.first(where: { $0.id == itemID })
    }

    public func updateMetadata(
        itemID: StashItem.ID,
        title: String?,
        kind: StashItemKind?,
        group: String?,
        tags: [String]?,
        pinSlot: Int?,
        isFloating: Bool?,
        now: Date
    ) throws -> StashItem? {
        lock.lock()
        defer { lock.unlock() }

        guard let index = items.firstIndex(where: { $0.id == itemID }) else {
            return nil
        }

        if let title {
            items[index].title = StashItem.normalizedTitle(title)
        }
        if let kind {
            items[index].kind = kind
        }
        if let group {
            items[index].group = StashItem.normalizedGroup(group)
        }
        if let tags {
            items[index].tags = StashItem.normalizedTags(tags)
        }
        if let pinSlot {
            items[index].pinSlot = Self.normalizedPinSlot(pinSlot)
            items[index].isPinned = true
            clearPinSlot(items[index].pinSlot, except: itemID)
        }
        if let isFloating {
            items[index].isFloating = isFloating
        }
        items[index].updatedAt = now
        items.sort(by: Self.sort)
        return items.first(where: { $0.id == itemID })
    }

    public func recordUse(itemID: StashItem.ID, now: Date) throws -> StashItem? {
        lock.lock()
        defer { lock.unlock() }

        guard let index = items.firstIndex(where: { $0.id == itemID }) else {
            return nil
        }

        items[index].useCount += 1
        items[index].lastUsedAt = now
        return items[index]
    }

    public func delete(itemID: StashItem.ID) throws -> Bool {
        lock.lock()
        defer { lock.unlock() }

        let originalCount = items.count
        items.removeAll { $0.id == itemID }
        normalizedTexts.removeValue(forKey: itemID)
        return items.count != originalCount
    }

    public func insert(_ item: StashItem, normalizedText: String) throws {
        lock.lock()
        defer { lock.unlock() }

        if let duplicate = items.first(where: { normalizedTexts[$0.id] == normalizedText }) {
            throw StashMutationError.duplicateText(existingID: duplicate.id)
        }

        clearPinSlot(item.pinSlot, except: item.id)
        normalizedTexts[item.id] = normalizedText
        items.append(item)
        items.sort(by: Self.sort)
    }

    public func enforceRetention(
        configuration: StashConfiguration,
        now: Date
    ) throws -> StashPruneResult {
        lock.lock()
        defer { lock.unlock() }

        archivedItems.removeAll { StashRules.isExpired($0.stashItem, configuration: configuration, now: now) }
        let result = StashRules.prune(items: items, configuration: configuration, now: now)
        for item in items where result.archivedItemIDs.contains(item.id) {
            archivedItems.removeAll { $0.id == item.id }
            archivedItems.append(
                ArchivedStashItem(item: item, archivedAt: now, archiveReason: "capacity_overflow")
            )
        }
        for itemID in result.removedItemIDs {
            normalizedTexts.removeValue(forKey: itemID)
        }
        items.removeAll { result.removedItemIDs.contains($0.id) }
        archivedItems.sort(by: Self.archiveSort)
        return StashPruneResult(keptItems: items, removals: result.removals)
    }

    public func deleteArchivedItem(itemID: StashItem.ID) throws -> Bool {
        lock.lock()
        defer { lock.unlock() }

        let originalCount = archivedItems.count
        archivedItems.removeAll { $0.id == itemID }
        return archivedItems.count < originalCount
    }

    public func clearRemovedText() throws {}

    public func clearArchive() throws -> Int {
        lock.lock()
        defer { lock.unlock() }

        defer { archivedItems = [] }
        return archivedItems.count
    }

    public func restoreArchivedItem(itemID: StashItem.ID, now: Date) throws -> StashItem? {
        lock.lock()
        defer { lock.unlock() }

        guard let archiveIndex = archivedItems.firstIndex(where: { $0.id == itemID }) else {
            return nil
        }

        var item = archivedItems[archiveIndex].stashItem
        let normalizedText = StashRules.normalize(item.text, trimWhitespace: true)
        if let duplicate = items.first(where: { $0.id != itemID && normalizedTexts[$0.id] == normalizedText }) {
            throw StashMutationError.duplicateText(existingID: duplicate.id)
        }

        _ = archivedItems.remove(at: archiveIndex)
        item.updatedAt = now
        items.removeAll { $0.id == itemID }
        normalizedTexts[itemID] = normalizedText
        items.insert(item, at: 0)
        items.sort(by: Self.sort)
        return item
    }

    public func clearUnpinned() throws -> Int {
        lock.lock()
        defer { lock.unlock() }

        let originalCount = items.count
        let removedIDs = items.filter { !$0.isProtectedFromCleanup }.map(\.id)
        items.removeAll { !$0.isProtectedFromCleanup }
        for itemID in removedIDs {
            normalizedTexts.removeValue(forKey: itemID)
        }
        return originalCount - items.count
    }

    private static func sort(_ lhs: StashItem, _ rhs: StashItem) -> Bool {
        if lhs.updatedAt == rhs.updatedAt {
            return lhs.createdAt > rhs.createdAt
        }

        return lhs.updatedAt > rhs.updatedAt
    }

    private static func archiveSort(_ lhs: ArchivedStashItem, _ rhs: ArchivedStashItem) -> Bool {
        if lhs.archivedAt == rhs.archivedAt {
            return lhs.updatedAt > rhs.updatedAt
        }

        return lhs.archivedAt > rhs.archivedAt
    }

    private func clearPinSlot(_ pinSlot: Int?, except itemID: StashItem.ID) {
        guard let pinSlot else {
            return
        }

        for index in items.indices where items[index].id != itemID && items[index].pinSlot == pinSlot {
            items[index].pinSlot = nil
        }
    }

    private static func normalizedPinSlot(_ slot: Int) -> Int? {
        (1...9).contains(slot) ? slot : nil
    }
}
