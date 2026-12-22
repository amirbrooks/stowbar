import Foundation
import Testing
@testable import StowbarCore

struct GroupStorageTests {
    private static func repositories() throws -> [any StashRepository] {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
            .appendingPathComponent("stowbar.sqlite")
        return [try SQLiteStashRepository(databaseURL: url), InMemoryStashRepository()]
    }

    @MainActor
    @Test
    func movingKeepsTagsAndNeverRemovesPromptProtection() throws {
        for repository in try Self.repositories() {
            let service = StashCommandService(repository: repository)
            let id = try #require(try service.put(text: "Prompt", kind: .prompt, tags: ["b", "a"])).id
            let clipID = try #require(try service.put(text: "Clip")).id
            let store = ShelfStore(service: service)

            store.move(id, toGroup: "  Research\n")
            store.move(clipID, toGroup: StashItem.promptsGroup)

            let moved = try #require(store.item(withID: id))
            #expect(moved.groupName == "Research")
            #expect(moved.kind == .prompt)
            #expect(moved.tags == ["a", "b"])
            #expect(store.item(withID: clipID)?.kind == .prompt)
        }
    }

    @Test
    func filedItemsSurviveCleanupUntilTheyAreUnsortedAgain() throws {
        for repository in try Self.repositories() {
            let start = Date(timeIntervalSinceReferenceDate: 1_000)
            let service = StashCommandService(
                configuration: StashConfiguration(maxItems: 1, expirationInterval: 60),
                repository: repository
            )
            let filed = try #require(try service.put(text: "Filed", group: "Research", now: start))
            try service.put(text: "One", now: start.addingTimeInterval(1))
            try service.put(text: "Two", now: start.addingTimeInterval(2))
            #expect(Set(try service.list().map(\.text)) == ["Filed", "Two"])

            try service.enforceRetention(now: start.addingTimeInterval(1_000))
            #expect(try service.list().map(\.text) == ["Filed"])
            #expect(try service.clearUnpinned(now: start) == 0)

            try service.updateMetadata(itemID: filed.id, group: StashItem.unsortedGroup, now: start)
            #expect(try service.clearUnpinned(now: start) == 1)
        }
    }

    @Test
    func groupSurvivesArchivingAndRestoring() throws {
        for repository in try Self.repositories() {
            let start = Date(timeIntervalSinceReferenceDate: 1_000)
            let service = StashCommandService(configuration: StashConfiguration(maxItems: 1), repository: repository)
            let first = try #require(try service.put(text: "First", group: StashItem.unsortedGroup, tags: ["x"], now: start))
            try service.put(text: "Second", now: start.addingTimeInterval(1))

            let archived = try #require(try service.getArchived(first.id))
            #expect(archived.group == StashItem.unsortedGroup)
            #expect(archived.archiveReason == "capacity_overflow")
            #expect(try service.restoreArchived(itemID: first.id, now: start.addingTimeInterval(2))?.group == StashItem.unsortedGroup)
        }
    }

    @MainActor
    @Test
    func undoingADeletePutsBackEveryDetail() throws {
        for repository in try Self.repositories() {
            let service = StashCommandService(repository: repository)
            let id = try #require(try service.put(text: "Body", title: "Name", kind: .note, group: "Research", tags: ["t"])).id
            try service.updateMetadata(itemID: id, pinSlot: 4)
            try service.recordUse(itemID: id)
            let store = ShelfStore(service: service)
            let item = try #require(store.item(withID: id))

            store.delete(id)
            #expect(store.items.isEmpty)
            try store.restore(item)
            #expect(store.items == [item])

            store.delete(id)
            store.ingest(text: "Body")
            #expect(throws: StashMutationError.self) { try store.restore(item) }
            #expect(store.storageErrorMessage == nil, "Saving the same text again is not a storage fault.")
            #expect(store.items.count == 1)
        }
    }

    @Test
    func undoKeepsAnItemThatCleanupWouldTakeAgain() throws {
        for repository in try Self.repositories() {
            let start = Date(timeIntervalSinceReferenceDate: 1_000)
            let service = StashCommandService(
                configuration: StashConfiguration(maxItems: 1, expirationInterval: 60),
                repository: repository
            )
            let old = try #require(try service.put(text: "Old", now: start))
            try service.delete(itemID: old.id)
            try service.put(text: "New", now: start.addingTimeInterval(100))

            try service.insert(old, now: start.addingTimeInterval(101))
            try service.enforceRetention(now: start.addingTimeInterval(102))

            #expect(try service.get(old.id)?.text == "Old")
        }
    }

    @Test
    func itemsSavedBeforeGroupsExistedStillDecode() throws {
        let json = #"{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","text":"Old","isPinned":false,"createdAt":0,"updatedAt":0,"tags":["client work"]}"#
        let item = try JSONDecoder().decode(StashItem.self, from: Data(json.utf8))

        #expect(item.group == nil)
        #expect(item.groupName == "Client work")
        #expect(item.isProtectedFromCleanup, "It shows in a group, so Delete Unsorted must leave it.")
    }
}
