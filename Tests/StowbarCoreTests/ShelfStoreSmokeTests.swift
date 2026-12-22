import Foundation
import Testing
@testable import StowbarCore

struct ShelfStoreSmokeTests {
    @MainActor
    @Test
    func ingestAddsAnItem() {
        let store = ShelfStore()

        #expect(store.ingest(text: "Draft prompt"))
        #expect(store.items.count == 1)
        #expect(store.items.first?.text == "Draft prompt")
    }

    @MainActor
    @Test
    func updateTextEditsExistingItem() throws {
        let store = ShelfStore()

        #expect(store.ingest(text: "Draft prompt"))
        let itemID = try #require(store.items.first?.id)

        try store.updateText(itemID, text: "Revised prompt")

        #expect(store.items.first?.id == itemID)
        #expect(store.items.first?.text == "Revised prompt")
    }

    @MainActor
    @Test
    func updateConfigurationEnforcesNewCapacity() {
        let older = StashItem(
            id: makeID(1),
            text: "Older",
            createdAt: Date(timeIntervalSince1970: 1),
            updatedAt: Date(timeIntervalSince1970: 1)
        )
        let newer = StashItem(
            id: makeID(2),
            text: "Newer",
            createdAt: Date(timeIntervalSince1970: 2),
            updatedAt: Date(timeIntervalSince1970: 2)
        )
        let service = StashCommandService(
            configuration: StashConfiguration(maxItems: 8),
            repository: InMemoryStashRepository(items: [older, newer])
        )
        let store = ShelfStore(service: service)

        store.updateConfiguration(StashConfiguration(maxItems: 1), now: Date(timeIntervalSince1970: 3))

        #expect(store.items.map(\.id) == [newer.id])
    }

    @MainActor
    @Test
    func unavailableStoreDoesNotAcceptStashes() {
        let store = ShelfStore.unavailable(storageErrorMessage: "SQLite unavailable.")

        #expect(!store.isStorageAvailable)
        #expect(store.storageErrorMessage == "SQLite unavailable.")
        #expect(!store.ingest(text: "Draft prompt"))
        #expect(store.items.isEmpty)
    }

    @MainActor
    @Test
    func clearUnpinnedReturnsTheRemovedCount() {
        let store = ShelfStore()
        #expect(store.ingest(text: "First"))
        #expect(store.ingest(text: "Second"))

        #expect(store.clearUnpinned() == 2)
        #expect(store.items.isEmpty)
        #expect(store.storageErrorMessage == nil)
    }
}

private func makeID(_ value: UInt8) -> UUID {
    UUID(uuid: (
        0, 0, 0, 0,
        0, 0,
        0, 0,
        0, 0,
        0, 0, 0, 0, 0, value
    ))
}
