import Foundation
import Testing
@testable import StowbarCore

struct StashCommandServiceTests {
    @Test
    func putDeduplicatesNormalizedTextAndMovesItemToFront() throws {
        let now = Date(timeIntervalSince1970: 1_000)
        let config = StashConfiguration(maxItems: 8, trimWhitespace: true, expirationInterval: nil)
        let older = makeItem(
            "Other prompt",
            id: makeID(1),
            createdAt: now.addingTimeInterval(-120),
            updatedAt: now.addingTimeInterval(-120)
        )
        let duplicate = makeItem(
            "Draft prompt",
            id: makeID(2),
            isPinned: true,
            createdAt: now.addingTimeInterval(-240),
            updatedAt: now.addingTimeInterval(-240)
        )
        let repository = InMemoryStashRepository(items: [older, duplicate])
        let service = StashCommandService(configuration: config, repository: repository)

        let item = try service.put(text: "\n  Draft prompt  ", now: now)
        let items = try service.list(now: now)

        #expect(item?.id == duplicate.id)
        #expect(item?.text == "Draft prompt")
        #expect(item?.isPinned == true)
        #expect(items.map(\.id) == [duplicate.id, older.id])
    }

    @Test
    func putPreservesPinnedItemsAndArchivesUnpinnedOverflow() throws {
        let now = Date(timeIntervalSince1970: 2_000)
        let config = StashConfiguration(maxItems: 1, trimWhitespace: true, expirationInterval: nil)
        let first = makeItem(
            "First",
            id: makeID(1),
            createdAt: now.addingTimeInterval(-30),
            updatedAt: now.addingTimeInterval(-30)
        )
        let pinned = makeItem(
            "Pinned",
            id: makeID(2),
            isPinned: true,
            createdAt: now.addingTimeInterval(-60),
            updatedAt: now.addingTimeInterval(-60)
        )
        let overflow = makeItem(
            "Overflow",
            id: makeID(3),
            createdAt: now.addingTimeInterval(-90),
            updatedAt: now.addingTimeInterval(-90)
        )
        let secondPinned = makeItem(
            "Second pinned",
            id: makeID(4),
            isPinned: true,
            createdAt: now.addingTimeInterval(-120),
            updatedAt: now.addingTimeInterval(-120)
        )
        let service = StashCommandService(
            configuration: config,
            repository: InMemoryStashRepository(items: [first, pinned, overflow, secondPinned])
        )

        _ = try service.put(text: "Newest", now: now)
        let items = try service.list(now: now)
        let archivedItems = try service.listArchived()

        #expect(items.map(\.text) == ["Newest", "Pinned", "Second pinned"])
        #expect(items.filter(\.isPinned).count == 2)
        #expect(items.filter { !$0.isPinned }.count == 1)
        #expect(Set(archivedItems.map(\.id)) == Set([first.id, overflow.id]))
    }

    @Test
    func putHardDeletesExpiredUnpinnedItems() throws {
        let now = Date()
        let config = StashConfiguration(maxItems: 8, trimWhitespace: true, expirationInterval: 60)
        let expired = makeItem(
            "Expired",
            id: makeID(1),
            createdAt: now.addingTimeInterval(-300),
            updatedAt: now.addingTimeInterval(-120)
        )
        let pinnedExpired = makeItem(
            "Pinned expired",
            id: makeID(2),
            isPinned: true,
            createdAt: now.addingTimeInterval(-300),
            updatedAt: now.addingTimeInterval(-120)
        )
        let fresh = makeItem(
            "Fresh",
            id: makeID(3),
            createdAt: now.addingTimeInterval(-30),
            updatedAt: now.addingTimeInterval(-30)
        )
        let service = StashCommandService(
            configuration: config,
            repository: InMemoryStashRepository(items: [expired, pinnedExpired, fresh])
        )

        _ = try service.put(text: "Newest", now: now)
        let items = try service.list(now: now)
        let archivedItems = try service.listArchived()

        #expect(items.map(\.text) == ["Newest", "Fresh", "Pinned expired"])
        #expect(!items.contains(where: { $0.id == expired.id }))
        #expect(items.contains(where: { $0.id == pinnedExpired.id }))
        #expect(archivedItems.isEmpty)
    }

    @Test
    func listGetAndHealthDoNotPruneOverflow() throws {
        let now = Date(timeIntervalSince1970: 3_000)
        let overflow = makeItem(
            "Overflow",
            id: makeID(6),
            createdAt: now.addingTimeInterval(-60),
            updatedAt: now.addingTimeInterval(-60)
        )
        let kept = makeItem(
            "Kept",
            id: makeID(7),
            createdAt: now,
            updatedAt: now
        )
        let service = StashCommandService(
            configuration: StashConfiguration(maxItems: 1),
            repository: InMemoryStashRepository(items: [kept, overflow])
        )

        #expect(try service.list(now: now).map(\.id) == [kept.id, overflow.id])
        #expect(try service.get(overflow.id, now: now)?.id == overflow.id)
        #expect(try service.health(now: now).itemCount == 2)
        #expect(try service.listArchived().isEmpty)
    }

    @Test
    func enforceRetentionAppliesUpdatedCapacityPolicy() throws {
        let now = Date(timeIntervalSince1970: 3_500)
        let oldest = makeItem(
            "Oldest",
            id: makeID(13),
            createdAt: now.addingTimeInterval(-180),
            updatedAt: now.addingTimeInterval(-180)
        )
        let older = makeItem(
            "Older",
            id: makeID(14),
            createdAt: now.addingTimeInterval(-120),
            updatedAt: now.addingTimeInterval(-120)
        )
        let newest = makeItem(
            "Newest",
            id: makeID(15),
            createdAt: now,
            updatedAt: now
        )
        let service = StashCommandService(
            configuration: StashConfiguration(maxItems: 1, trimWhitespace: true),
            repository: InMemoryStashRepository(items: [oldest, older, newest])
        )

        let result = try service.enforceRetention(now: now)

        #expect(result.archivedItemIDs.sorted { $0.uuidString < $1.uuidString } == [oldest.id, older.id].sorted { $0.uuidString < $1.uuidString })
        #expect(try service.list(now: now).map(\.id) == [newest.id])
        #expect(Set(try service.listArchived().map(\.id)) == Set([oldest.id, older.id]))
    }

    @Test
    func archivedItemsCanBeRestored() throws {
        let now = Date(timeIntervalSince1970: 4_000)
        let archived = ArchivedStashItem(
            id: makeID(8),
            text: "Archived prompt",
            isPinned: false,
            createdAt: now.addingTimeInterval(-120),
            updatedAt: now.addingTimeInterval(-120),
            archivedAt: now.addingTimeInterval(-60),
            archiveReason: "retention_policy"
        )
        let service = StashCommandService(
            configuration: StashConfiguration(maxItems: 8),
            repository: InMemoryStashRepository(archivedItems: [archived])
        )

        let restored = try service.restoreArchived(itemID: archived.id, now: now)

        #expect(restored?.id == archived.id)
        #expect(try service.get(archived.id, now: now)?.text == "Archived prompt")
        #expect(try service.listArchived().isEmpty)
    }

    @Test
    func updateTextReplacesExistingItemWithoutMergingDuplicates() throws {
        let now = Date(timeIntervalSince1970: 4_500)
        let older = makeItem(
            "Older draft",
            id: makeID(9),
            createdAt: now.addingTimeInterval(-120),
            updatedAt: now.addingTimeInterval(-120)
        )
        let editable = makeItem(
            "Original draft",
            id: makeID(10),
            createdAt: now.addingTimeInterval(-60),
            updatedAt: now.addingTimeInterval(-60)
        )
        let service = StashCommandService(
            configuration: StashConfiguration(maxItems: 8, trimWhitespace: true),
            repository: InMemoryStashRepository(items: [older, editable])
        )

        let updated = try service.updateText(itemID: editable.id, text: "\n Revised draft  ", now: now)
        let items = try service.list(now: now)

        #expect(updated?.id == editable.id)
        #expect(updated?.text == "Revised draft")
        #expect(items.map(\.id) == [editable.id, older.id])
        #expect(items.first?.updatedAt == now)
    }

    @Test
    func updateTextRejectsEmptyAndDuplicateText() throws {
        let now = Date(timeIntervalSince1970: 4_600)
        let first = makeItem(
            "First draft",
            id: makeID(11),
            createdAt: now.addingTimeInterval(-120),
            updatedAt: now.addingTimeInterval(-120)
        )
        let second = makeItem(
            "Second draft",
            id: makeID(12),
            createdAt: now.addingTimeInterval(-60),
            updatedAt: now.addingTimeInterval(-60)
        )
        let service = StashCommandService(
            configuration: StashConfiguration(maxItems: 8, trimWhitespace: true),
            repository: InMemoryStashRepository(items: [first, second])
        )

        #expect(throws: StashMutationError.emptyText) {
            try service.updateText(itemID: second.id, text: "   ", now: now)
        }

        #expect(throws: StashMutationError.duplicateText(existingID: first.id)) {
            try service.updateText(itemID: second.id, text: " First draft ", now: now)
        }
    }

    @Test
    func updateMetadataClassifiesPinsAndFloatsItems() throws {
        let now = Date(timeIntervalSince1970: 4_700)
        let first = makeItem("First prompt", id: makeID(16), createdAt: now.addingTimeInterval(-120), updatedAt: now.addingTimeInterval(-120))
        let second = makeItem("Second prompt", id: makeID(17), createdAt: now.addingTimeInterval(-60), updatedAt: now.addingTimeInterval(-60))
        let service = StashCommandService(
            configuration: StashConfiguration(maxItems: 8, trimWhitespace: true),
            repository: InMemoryStashRepository(items: [first, second])
        )

        let updated = try service.updateMetadata(
            itemID: first.id,
            kind: .prompt,
            pinSlot: 1,
            isFloating: true,
            now: now
        )

        #expect(updated?.kind == .prompt)
        #expect(updated?.isPinned == true)
        #expect(updated?.pinSlot == 1)
        #expect(updated?.isFloating == true)

        _ = try service.updateMetadata(itemID: second.id, pinSlot: 1, now: now.addingTimeInterval(30))
        let items = try service.list(now: now)
        #expect(items.first(where: { $0.id == first.id })?.pinSlot == nil)
        #expect(items.first(where: { $0.id == second.id })?.pinSlot == 1)
    }

    @Test
    func unpinClearsQuickPinSlot() throws {
        let now = Date(timeIntervalSince1970: 4_800)
        let item = makeItem("Pinned prompt", id: makeID(18), isPinned: true, createdAt: now, updatedAt: now)
        let service = StashCommandService(
            configuration: StashConfiguration(maxItems: 8, trimWhitespace: true),
            repository: InMemoryStashRepository(items: [item])
        )

        _ = try service.updateMetadata(itemID: item.id, pinSlot: 2, now: now)
        _ = try service.setPinned(false, itemID: item.id, now: now.addingTimeInterval(10))

        let loaded = try #require(try service.get(item.id))
        #expect(loaded.isPinned == false)
        #expect(loaded.pinSlot == nil)
    }

    @Test
    func defaultConfigurationKeepsUnpinnedItemsUntilDeleted() throws {
        let now = Date()
        let olderThanADay = makeItem(
            "Older than the previous default",
            id: makeID(5),
            createdAt: now.addingTimeInterval(-60 * 60 * 48),
            updatedAt: now.addingTimeInterval(-60 * 60 * 48)
        )
        let service = StashCommandService(
            configuration: .default,
            repository: InMemoryStashRepository(items: [olderThanADay])
        )

        let items = try service.list(now: now)

        #expect(items.map(\.id) == [olderThanADay.id])
        #expect(StashConfiguration.default.expirationInterval == nil)
    }

    @Test
    func inMemoryRepositoryDoesNotLeakBetweenInstances() throws {
        let first = InMemoryStashRepository()
        let second = InMemoryStashRepository()
        let item = makeItem(
            "Temporary",
            id: makeID(1),
            createdAt: Date(timeIntervalSince1970: 1),
            updatedAt: Date(timeIntervalSince1970: 1)
        )

        _ = try first.upsert(
            text: item.text,
            normalizedText: StashRules.normalize(item.text, trimWhitespace: true),
            pin: item.isPinned,
            now: item.updatedAt
        )

        let loaded = try second.listItems()
        #expect(loaded.isEmpty)
    }

    @Test
    func healthReflectsRetentionConfiguration() throws {
        let config = StashConfiguration(maxItems: 64, trimWhitespace: true, expirationInterval: nil)
        let service = StashCommandService(configuration: config, repository: InMemoryStashRepository())

        let health = try service.health()

        #expect(health.maxUnpinnedItems == 64)
        #expect(health.expirationInterval == nil)
        #expect(health.archivedItemCount == 0)
    }
}

private func makeItem(
    _ text: String,
    id: UUID,
    isPinned: Bool = false,
    createdAt: Date,
    updatedAt: Date
) -> StashItem {
    StashItem(
        id: id,
        text: text,
        isPinned: isPinned,
        createdAt: createdAt,
        updatedAt: updatedAt
    )
}

private func makeID(_ suffix: Int) -> UUID {
    UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", suffix))!
}
