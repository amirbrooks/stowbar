import Foundation
import SQLite3
import Testing
@testable import StowbarCore

/// Both repositories implement the same rules, so each rule runs against both.
struct PromptStorageTests {
    enum Storage: CaseIterable, Sendable {
        case memory
        case sqlite

        func makeRepository() throws -> any StashRepository {
            switch self {
            case .memory:
                return InMemoryStashRepository()
            case .sqlite:
                return try SQLiteStashRepository(databaseURL: temporaryDatabaseURL())
            }
        }
    }

    private let start = Date(timeIntervalSince1970: 10_000)

    @Test
    func previewsReadCleanlyForWindowsLineEndingsAndHeadings() {
        let item = StashItem(text: "## Plan\r\nOne\r\nTwo")
        #expect(item.displayTitle == "Plan")
        #expect(item.displayBody == "One\nTwo")
    }

    @MainActor
    @Test
    func titleEditFailsLoudlyWhenAnotherProcessDeletedTheItem() throws {
        let repository = try SQLiteStashRepository(databaseURL: temporaryDatabaseURL())
        let service = StashCommandService(repository: repository)
        let store = ShelfStore(service: service)
        #expect(store.ingest(text: "Body"))
        let item = try #require(store.items.first)
        _ = try service.delete(itemID: item.id)

        #expect(throws: StashMutationError.itemNotFound) {
            try store.updateDetails(item.id, text: "Body", title: "New", tags: [])
        }
    }

    @Test
    func cleanupKeepsItemsWhoseAccentsAreEncodedDifferently() {
        let composed = StashItem(text: "caf\u{E9}", title: "Kept", kind: .prompt)
        let decomposed = StashItem(text: "cafe\u{301}")
        let result = StashRules.prune(items: [decomposed, composed], configuration: StashConfiguration(), now: .now)
        #expect(result.keptItems.count == 2)
    }

    @Test(arguments: Storage.allCases)
    func promptsSurviveExpiryCapacityAndClear(storage: Storage) throws {
        let service = StashCommandService(
            configuration: StashConfiguration(maxItems: 1, expirationInterval: 60),
            repository: try storage.makeRepository()
        )
        let prompt = try #require(try service.put(text: "Prompt", kind: .prompt, now: start))
        let later = start.addingTimeInterval(3_600)
        try service.put(text: "Clip one", now: later)
        try service.put(text: "Clip two", now: later.addingTimeInterval(1))

        #expect(try service.list().map(\.text) == ["Clip two", "Prompt"])
        #expect(try service.clearUnpinned(now: later) == 1)
        #expect(try service.list().map(\.id) == [prompt.id])
    }

    @Test(arguments: Storage.allCases)
    func putAppliesDetailsAndMetadataCanClearTheTitle(storage: Storage) throws {
        let service = StashCommandService(repository: try storage.makeRepository())
        let item = try #require(
            try service.put(text: "Body", title: " My\nprompt ", kind: .prompt, tags: ["B", "a"], now: start)
        )

        #expect(item.title == "My prompt")
        #expect(item.kind == .prompt)
        #expect(item.tags == ["a", "b"])
        #expect(try service.get(item.id) == item)

        // Stashing the same text again must not strip what the user added.
        #expect(try service.put(text: "Body", now: start)?.title == "My prompt")

        #expect(try service.updateMetadata(itemID: item.id, title: "", now: start)?.title == nil)
        #expect(try service.get(item.id)?.tags == ["a", "b"])
    }

    @Test(arguments: Storage.allCases)
    func recordingUseKeepsTheEditDate(storage: Storage) throws {
        let service = StashCommandService(repository: try storage.makeRepository())
        let item = try #require(try service.put(text: "Body", now: start))
        let later = start.addingTimeInterval(60)

        try service.recordUse(itemID: item.id, now: later)
        try service.recordUse(itemID: item.id, now: later)

        let used = try #require(try service.get(item.id))
        #expect(used.useCount == 2)
        #expect(used.lastUsedAt == later)
        #expect(used.updatedAt == start)
        #expect(try service.recordUse(itemID: UUID()) == nil)
    }

    @Test(arguments: Storage.allCases)
    func archivedItemsKeepTheirDetails(storage: Storage) throws {
        let service = StashCommandService(
            configuration: StashConfiguration(maxItems: 1),
            repository: try storage.makeRepository()
        )
        let item = try #require(try service.put(text: "Old", title: "Named", group: StashItem.unsortedGroup, tags: ["x"], now: start))
        try service.recordUse(itemID: item.id, now: start)
        try service.put(text: "New", now: start.addingTimeInterval(1))

        let restored = try #require(try service.restoreArchived(itemID: item.id, now: start.addingTimeInterval(2)))

        #expect(restored.title == "Named")
        #expect(restored.useCount == 1)
        #expect(try service.get(item.id)?.lastUsedAt == start)
        #expect(try service.get(item.id)?.tags == ["x"])
    }

    @Test(arguments: Storage.allCases)
    func multilineTextKeepsItsFormatting(storage: Storage) throws {
        let service = StashCommandService(repository: try storage.makeRepository())
        let code = "    if ready {\r\n\t  run()\n\n    }"
        let item = try #require(try service.put(text: "\n  \n\(code)\n\n", now: start))

        #expect(try service.get(item.id)?.text == code)
        #expect(try service.put(text: code, now: start)?.id == item.id, "The same text must not be saved twice.")
        #expect(try service.updateText(itemID: item.id, text: "  - a\n    - b\n", now: start)?.text == "  - a\n    - b")
        #expect(try service.put(text: "  one line ", now: start)?.text == "one line")
    }

    @Test
    func opensADatabaseFromBeforeTitlesExisted() throws {
        let url = temporaryDatabaseURL()
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        var database: OpaquePointer?
        #expect(sqlite3_open(url.path, &database) == SQLITE_OK)
        let columns = """
            id TEXT PRIMARY KEY NOT NULL, text TEXT NOT NULL, normalized_text TEXT NOT NULL UNIQUE,
            is_pinned INTEGER NOT NULL DEFAULT 0, kind TEXT NOT NULL DEFAULT 'clip',
            tags_json TEXT NOT NULL DEFAULT '[]', pin_slot INTEGER, is_floating INTEGER NOT NULL DEFAULT 0,
            created_at REAL NOT NULL, updated_at REAL NOT NULL
            """
        let id = UUID()
        #expect(sqlite3_exec(database, """
            CREATE TABLE stash_items (\(columns));
            CREATE TABLE archived_stash_items (\(columns), archived_at REAL NOT NULL, archive_reason TEXT NOT NULL);
            INSERT INTO stash_items (id, text, normalized_text, kind, pin_slot, is_pinned, created_at, updated_at)
            VALUES ('\(id.uuidString)', 'Kept', 'Kept', 'prompt', 3, 1, 1, 2);
            """, nil, nil, nil) == SQLITE_OK)
        sqlite3_close(database)

        // Opening twice checks that the migration can run again safely.
        _ = try SQLiteStashRepository(databaseURL: url)
        let item = try #require(try SQLiteStashRepository(databaseURL: url).item(withID: id))

        #expect(item.text == "Kept")
        #expect(item.kind == .prompt)
        #expect(item.pinSlot == 3)
        #expect(item.title == nil)
        #expect(item.useCount == 0)
        #expect(item.lastUsedAt == nil)
        #expect(item.group == nil)
        #expect(item.groupName == "Prompts")
    }

    @MainActor
    @Test
    func updateDetailsRejectsDuplicateTextBeforeChangingTheTitle() throws {
        let store = ShelfStore()
        store.ingest(text: "First")
        store.ingest(text: "Second", group: StashItem.promptsGroup)
        let item = try #require(store.items.first { $0.text == "Second" })

        #expect(throws: StashMutationError.self) {
            try store.updateDetails(item.id, text: "First", title: "New", tags: [])
        }
        #expect(store.item(withID: item.id)?.title == nil)

        try store.updateDetails(item.id, text: "Third", title: "New", tags: ["t"])
        #expect(store.item(withID: item.id)?.text == "Third")
        #expect(store.item(withID: item.id)?.title == "New")
        #expect(store.item(withID: item.id)?.tags == ["t"])

        store.delete(item.id)
        #expect(throws: StashMutationError.itemNotFound) {
            try store.updateDetails(item.id, text: "Lost", title: "", tags: [])
        }
        #expect(throws: StashMutationError.itemNotFound) {
            try store.updateText(item.id, text: "Lost")
        }
    }
}

private func temporaryDatabaseURL() -> URL {
    FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString, isDirectory: true)
        .appendingPathComponent("stowbar.sqlite", isDirectory: false)
}
