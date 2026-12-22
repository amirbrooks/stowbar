import Foundation
import Testing
@testable import StowbarCore

struct SQLiteStashRepositoryTests {
    @Test
    func sqliteRepositoryRoundTripsItems() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let databaseURL = directory.appendingPathComponent("stowbar.sqlite", isDirectory: false)
        let repository = try SQLiteStashRepository(databaseURL: databaseURL)
        let now = Date(timeIntervalSince1970: 4_000)

        let inserted = try repository.upsert(
            text: "Alpha",
            normalizedText: "Alpha",
            pin: true,
            now: now
        )

        let loaded = try repository.listItems()
        #expect(loaded == [inserted])
        #expect(FileManager.default.fileExists(atPath: databaseURL.path))
    }

    @Test
    func sqliteRepositoryArchivesAndRestoresPrunedItems() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let databaseURL = directory.appendingPathComponent("stowbar.sqlite", isDirectory: false)
        let repository = try SQLiteStashRepository(databaseURL: databaseURL)
        let now = Date(timeIntervalSince1970: 5_000)
        let inserted = try repository.upsert(
            text: "Long-lived prompt",
            normalizedText: "Long-lived prompt",
            pin: false,
            now: now.addingTimeInterval(-60)
        )

        let applied = try repository.enforceRetention(
            configuration: StashConfiguration(maxItems: 0),
            now: now
        )

        #expect(applied.archivedItemIDs == [inserted.id])
        #expect(try repository.listItems().isEmpty)
        #expect(try repository.archivedItemCount() == 1)
        #expect(try repository.listArchivedItems(limit: nil).map(\.id) == [inserted.id])

        let restored = try repository.restoreArchivedItem(itemID: inserted.id, now: now.addingTimeInterval(60))

        #expect(restored?.id == inserted.id)
        #expect(try repository.listArchivedItems(limit: nil).isEmpty)
        #expect(try repository.listItems().map(\.id) == [inserted.id])
    }

    @Test
    func sqliteRepositoryUpdatesTextByIDAndRejectsDuplicates() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let databaseURL = directory.appendingPathComponent("stowbar.sqlite", isDirectory: false)
        let repository = try SQLiteStashRepository(databaseURL: databaseURL)
        let now = Date(timeIntervalSince1970: 6_000)
        let first = try repository.upsert(
            text: "First note",
            normalizedText: "First note",
            pin: false,
            now: now.addingTimeInterval(-120)
        )
        let second = try repository.upsert(
            text: "Second note",
            normalizedText: "Second note",
            pin: true,
            now: now.addingTimeInterval(-60)
        )

        let updated = try repository.updateText(
            itemID: second.id,
            text: "Updated note",
            normalizedText: "Updated note",
            now: now
        )

        #expect(updated?.id == second.id)
        #expect(updated?.text == "Updated note")
        #expect(updated?.isPinned == true)
        #expect(try repository.listItems().map(\.id) == [second.id, first.id])

        #expect(throws: StashMutationError.duplicateText(existingID: first.id)) {
            try repository.updateText(
                itemID: second.id,
                text: "First note",
                normalizedText: "First note",
                now: now.addingTimeInterval(60)
            )
        }
    }

    @Test
    func sqliteRepositoryRejectsRestoreThatDuplicatesActiveText() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let databaseURL = directory.appendingPathComponent("stowbar.sqlite", isDirectory: false)
        let repository = try SQLiteStashRepository(databaseURL: databaseURL)
        let now = Date(timeIntervalSince1970: 7_000)
        let archived = try repository.upsert(
            text: "Duplicate note",
            normalizedText: "Duplicate note",
            pin: false,
            now: now.addingTimeInterval(-120)
        )

        _ = try repository.enforceRetention(
            configuration: StashConfiguration(maxItems: 0),
            now: now.addingTimeInterval(-60)
        )

        let active = try repository.upsert(
            text: "Duplicate note",
            normalizedText: "Duplicate note",
            pin: false,
            now: now
        )

        #expect(throws: StashMutationError.duplicateText(existingID: active.id)) {
            try repository.restoreArchivedItem(itemID: archived.id, now: now.addingTimeInterval(60))
        }

        #expect(try repository.listItems().map(\.id) == [active.id])
        #expect(try repository.listArchivedItems(limit: nil).map(\.id) == [archived.id])
    }

    @Test
    func sqliteRepositoryRoundTripsMetadataAndQuickPinSlots() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let databaseURL = directory.appendingPathComponent("stowbar.sqlite", isDirectory: false)
        let repository = try SQLiteStashRepository(databaseURL: databaseURL)
        let now = Date(timeIntervalSince1970: 8_000)
        let first = try repository.upsert(text: "First", normalizedText: "First", pin: false, now: now.addingTimeInterval(-60))
        let second = try repository.upsert(text: "Second", normalizedText: "Second", pin: false, now: now)

        let updated = try repository.updateMetadata(
            itemID: first.id,
            title: nil,
            kind: .prompt,
            group: nil,
            tags: ["Review"],
            pinSlot: 3,
            isFloating: true,
            now: now
        )

        #expect(updated?.kind == .prompt)
        #expect(updated?.tags == ["review"])
        #expect(updated?.isPinned == true)
        #expect(updated?.pinSlot == 3)
        #expect(updated?.isFloating == true)

        _ = try repository.updateMetadata(
            itemID: second.id,
            title: nil,
            kind: .example,
            group: nil,
            tags: nil,
            pinSlot: 3,
            isFloating: nil,
            now: now.addingTimeInterval(30)
        )

        let loaded = try repository.listItems()
        #expect(loaded.first(where: { $0.id == first.id })?.pinSlot == nil)
        #expect(loaded.first(where: { $0.id == second.id })?.pinSlot == 3)
        #expect(loaded.first(where: { $0.id == second.id })?.kind == .example)
    }

    @Test
    func retentionDoesNotDeleteAnItemChangedByAnotherConnection() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let databaseURL = directory.appendingPathComponent("stowbar.sqlite", isDirectory: false)
        let firstRepository = try SQLiteStashRepository(databaseURL: databaseURL)
        let secondRepository = try SQLiteStashRepository(databaseURL: databaseURL)
        let now = Date(timeIntervalSince1970: 9_000)
        let original = try firstRepository.upsert(
            text: "Keep this",
            normalizedText: "Keep this",
            pin: false,
            now: now
        )

        _ = try secondRepository.setPinned(true, for: original.id, now: now.addingTimeInterval(1))
        let applied = try firstRepository.enforceRetention(
            configuration: StashConfiguration(expirationInterval: 0),
            now: now.addingTimeInterval(2)
        )

        #expect(applied.removals.isEmpty)
        #expect(try firstRepository.item(withID: original.id)?.isPinned == true)
    }
}
