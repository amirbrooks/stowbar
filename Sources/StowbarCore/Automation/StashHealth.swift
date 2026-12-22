import Foundation

public struct StashHealth: Codable, Sendable {
    public let itemCount: Int
    public let archivedItemCount: Int
    public let storageKind: String
    public let storagePath: String?
    public let mutationNotificationName: String
    public let maxUnpinnedItems: Int
    public let expirationInterval: TimeInterval?

    public init(
        itemCount: Int,
        archivedItemCount: Int,
        storageKind: String,
        storagePath: String?,
        mutationNotificationName: String,
        maxUnpinnedItems: Int,
        expirationInterval: TimeInterval?
    ) {
        self.itemCount = itemCount
        self.archivedItemCount = archivedItemCount
        self.storageKind = storageKind
        self.storagePath = storagePath
        self.mutationNotificationName = mutationNotificationName
        self.maxUnpinnedItems = maxUnpinnedItems
        self.expirationInterval = expirationInterval
    }
}
