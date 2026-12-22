import Foundation

public struct ArchivedStashItem: Codable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public var text: String
    public var title: String?
    public var isPinned: Bool
    public var kind: StashItemKind
    public var group: String?
    public var tags: [String]
    public var pinSlot: Int?
    public var isFloating: Bool
    public var createdAt: Date
    public var updatedAt: Date
    public var useCount: Int
    public var lastUsedAt: Date?
    public var archivedAt: Date
    public var archiveReason: String

    public init(
        id: UUID,
        text: String,
        title: String? = nil,
        isPinned: Bool,
        kind: StashItemKind = .clip,
        group: String? = nil,
        tags: [String] = [],
        pinSlot: Int? = nil,
        isFloating: Bool = false,
        createdAt: Date,
        updatedAt: Date,
        useCount: Int = 0,
        lastUsedAt: Date? = nil,
        archivedAt: Date,
        archiveReason: String
    ) {
        self.id = id
        self.text = text
        self.title = StashItem.normalizedTitle(title)
        self.isPinned = isPinned
        self.kind = kind
        self.group = StashItem.normalizedGroup(group)
        self.tags = StashItem.normalizedTags(tags)
        self.pinSlot = pinSlot
        self.isFloating = isFloating
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.useCount = useCount
        self.lastUsedAt = lastUsedAt
        self.archivedAt = archivedAt
        self.archiveReason = archiveReason
    }

    public init(item: StashItem, archivedAt: Date, archiveReason: String) {
        self.init(
            id: item.id,
            text: item.text,
            title: item.title,
            isPinned: item.isPinned,
            kind: item.kind,
            group: item.group,
            tags: item.tags,
            pinSlot: item.pinSlot,
            isFloating: item.isFloating,
            createdAt: item.createdAt,
            updatedAt: item.updatedAt,
            useCount: item.useCount,
            lastUsedAt: item.lastUsedAt,
            archivedAt: archivedAt,
            archiveReason: archiveReason
        )
    }

    public var stashItem: StashItem {
        StashItem(
            id: id,
            text: text,
            title: title,
            isPinned: isPinned,
            kind: kind,
            group: group,
            tags: tags,
            pinSlot: pinSlot,
            isFloating: isFloating,
            createdAt: createdAt,
            updatedAt: updatedAt,
            useCount: useCount,
            lastUsedAt: lastUsedAt
        )
    }
}
