import Foundation
import StowbarCore

struct ItemListResponse: Encodable {
    let items: [StashItem]
}

struct ItemResponse: Encodable {
    let item: StashItem
}

struct ArchivedItemListResponse: Encodable {
    let items: [ArchivedStashItem]
}

struct ArchivedItemResponse: Encodable {
    let item: ArchivedStashItem
}

struct DeleteResponse: Encodable {
    let deleted: Bool
    let itemID: UUID
}

struct ClearResponse: Encodable {
    let removedCount: Int
}

struct CopyResponse: Encodable {
    let copied: Bool
    let itemID: UUID
}

struct ConfigurationResponse: Encodable {
    let configuration: StashConfiguration
}
