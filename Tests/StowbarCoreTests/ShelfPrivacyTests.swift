import Foundation
import SQLite3
import Testing
@testable import StowbarCore

struct ShelfPrivacyTests {
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private let day: TimeInterval = 60 * 60 * 24

    private func makeURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
            .appendingPathComponent("stowbar.sqlite", isDirectory: false)
    }

    private func isOnDisk(_ secret: String, at url: URL) throws -> Bool {
        try ["", "-wal"].contains { suffix in
            let path = url.path + suffix
            guard FileManager.default.fileExists(atPath: path) else { return false }
            return try Data(contentsOf: URL(fileURLWithPath: path)).range(of: Data(secret.utf8)) != nil
        }
    }

    @Test(arguments: [1, 2_000])
    func deletedTextLeavesTheFiles(repeats: Int) throws {
        let url = makeURL()
        let service = StashCommandService(repository: try SQLiteStashRepository(databaseURL: url))
        let secret = "correct-horse-battery"
        try service.put(text: "Keep me", now: now)
        let item = try #require(try service.put(text: String(repeating: secret + " ", count: repeats), now: now))
        #expect(try isOnDisk(secret, at: url))

        try service.delete(itemID: item.id)

        #expect(try !isOnDisk(secret, at: url))
        #expect(try service.list().map(\.text) == ["Keep me"])
    }

    @Test
    func editedAndExpiredTextLeavesTheFiles() throws {
        let url = makeURL()
        let service = StashCommandService(
            configuration: StashConfiguration(expirationInterval: day),
            repository: try SQLiteStashRepository(databaseURL: url)
        )
        let edited = try #require(try service.put(text: "first-secret", now: now))
        try service.put(text: "second-secret", now: now)

        try service.updateText(itemID: edited.id, text: "Harmless", now: now.addingTimeInterval(day))
        #expect(try !isOnDisk("first-secret", at: url))

        try service.enforceRetention(now: now.addingTimeInterval(day + 1))
        #expect(try !isOnDisk("second-secret", at: url))
        #expect(try service.list().map(\.text) == ["Harmless"])
    }

    @Test(arguments: [true, false])
    func archivedItemsExpireToo(usesSQLite: Bool) throws {
        let repository: any StashRepository = usesSQLite
            ? try SQLiteStashRepository(databaseURL: makeURL())
            : InMemoryStashRepository()
        let service = StashCommandService(
            configuration: StashConfiguration(maxItems: 1, expirationInterval: day),
            repository: repository
        )
        try service.put(text: "Older", now: now)
        try service.put(text: "Newer", now: now.addingTimeInterval(1))
        #expect(try service.listArchived().map(\.text) == ["Older"])

        try service.enforceRetention(now: now.addingTimeInterval(day))
        #expect(try service.listArchived().map(\.text) == ["Older"])

        try service.enforceRetention(now: now.addingTimeInterval(day + 0.5))
        #expect(try service.listArchived().isEmpty)
        #expect(try service.list().map(\.text) == ["Newer"])
    }

    @Test
    func archiveIsKeptWhenNothingExpires() throws {
        let service = StashCommandService(
            configuration: StashConfiguration(maxItems: 1, expirationInterval: nil),
            repository: try SQLiteStashRepository(databaseURL: makeURL())
        )
        try service.put(text: "Older", now: now)
        try service.put(text: "Newer", now: now.addingTimeInterval(1))

        try service.enforceRetention(now: now.addingTimeInterval(day * 1_000))

        #expect(try service.listArchived().map(\.text) == ["Older"])
    }

    @Test(arguments: [true, false])
    func archivedItemsCanBeDeleted(usesSQLite: Bool) throws {
        let repository: any StashRepository = usesSQLite
            ? try SQLiteStashRepository(databaseURL: makeURL())
            : InMemoryStashRepository()
        let service = StashCommandService(
            configuration: StashConfiguration(maxItems: 1, expirationInterval: nil),
            repository: repository
        )
        for offset in 0..<4 {
            try service.put(text: "Item \(offset)", now: now.addingTimeInterval(Double(offset)))
        }
        let archived = try service.listArchived()
        #expect(archived.count == 3)

        #expect(try service.deleteArchived(itemID: archived[0].id))
        #expect(try !service.deleteArchived(itemID: archived[0].id))
        #expect(try service.clearArchive() == 2)
        #expect(try service.listArchived().isEmpty)
        #expect(try service.list().map(\.text) == ["Item 3"])
    }

    @MainActor
    @Test
    func storeRemovesExpiredItemsWithoutAnEdit() throws {
        let service = StashCommandService(
            configuration: StashConfiguration(expirationInterval: day),
            repository: InMemoryStashRepository(items: [
                StashItem(text: "Loose", createdAt: now, updatedAt: now),
                StashItem(text: "Pinned", isPinned: true, createdAt: now, updatedAt: now),
            ])
        )
        let store = ShelfStore(service: service)

        store.removeExpiredItems(now: now.addingTimeInterval(day + 1))

        #expect(store.items.map(\.text) == ["Pinned"])
    }

    @Test
    func manyProcessesCanOpenANewShelfAtOnce() async throws {
        let url = makeURL()
        try await withThrowingTaskGroup(of: Void.self) { group in
            for index in 0..<40 {
                group.addTask {
                    let service = StashCommandService(
                        configuration: StashConfiguration(maxItems: 100, expirationInterval: nil),
                        repository: try SQLiteStashRepository(databaseURL: url)
                    )
                    try service.put(text: "Item \(index)")
                }
            }
            try await group.waitForAll()
        }

        #expect(try SQLiteStashRepository(databaseURL: url).listItems().count == 40)
    }

    @Test
    func textAfterANULIsKept() throws {
        let service = StashCommandService(repository: try SQLiteStashRepository(databaseURL: makeURL()))
        let item = try #require(try service.put(text: "abc\0def", pin: true, now: now))
        #expect(try service.get(item.id)?.text == "abcdef")

        #expect(throws: StashMutationError.self) { try service.updateText(itemID: item.id, text: "\0", now: now) }
        #expect(try service.get(item.id)?.text == "abcdef")
    }

    @Test
    func textDeletedByOlderVersionsLeavesTheFiles() throws {
        let url = makeURL()
        let service = StashCommandService(repository: try SQLiteStashRepository(databaseURL: url))
        try service.put(text: "Keep me", now: now)
        // What an older version did: delete without overwriting, and no upgrade mark.
        try runSQL("""
            PRAGMA user_version = 0; PRAGMA secure_delete = OFF;
            INSERT INTO stash_items (id, text, normalized_text, created_at, updated_at) VALUES ('x', 'old-secret', 'old-secret', 0, 0);
            DELETE FROM stash_items WHERE id = 'x'; PRAGMA wal_checkpoint(TRUNCATE);
            """, at: url)
        #expect(try isOnDisk("old-secret", at: url))

        let reopened = try SQLiteStashRepository(databaseURL: url)

        #expect(try !isOnDisk("old-secret", at: url))
        #expect(try reopened.listItems().map(\.text) == ["Keep me"])
    }

    @Test
    func replacedTitlesAndTagsLeaveTheFiles() throws {
        let url = makeURL()
        let service = StashCommandService(repository: try SQLiteStashRepository(databaseURL: url))
        let item = try #require(try service.put(text: "Text", title: "title-secret", tags: ["tag-secret"], now: now))

        try service.updateMetadata(itemID: item.id, title: "New", tags: ["new"], now: now)

        #expect(try !isOnDisk("title-secret", at: url))
        #expect(try !isOnDisk("tag-secret", at: url))
    }

    @MainActor
    @Test
    func hourlyCleanupFinishesADeleteAnotherProcessCouldNot() throws {
        let url = makeURL()
        let app = StashCommandService(repository: try SQLiteStashRepository(databaseURL: url))
        try app.put(text: "Keep me", now: now)
        try app.put(text: "shared-secret", now: now)
        let store = ShelfStore(service: app)
        store.removeExpiredItems(now: now)

        var reader: OpaquePointer?
        #expect(sqlite3_open(url.path, &reader) == SQLITE_OK)
        defer { sqlite3_close(reader) }
        sqlite3_exec(reader, "BEGIN; SELECT count(*) FROM stash_items", nil, nil, nil)
        let other = StashCommandService(repository: try SQLiteStashRepository(databaseURL: url))
        try other.delete(itemID: try #require(try other.list().first { $0.text == "shared-secret" }).id)
        #expect(try isOnDisk("shared-secret", at: url))
        sqlite3_exec(reader, "COMMIT", nil, nil, nil)

        store.removeExpiredItems(now: now)

        #expect(try !isOnDisk("shared-secret", at: url))
        #expect(store.items.map(\.text) == ["Keep me"])
    }

    @MainActor
    @Test
    func storeShowsTheSavedSettings() {
        let saved = StashConfiguration(maxItems: 16, expirationInterval: day)

        let store = ShelfStore(service: StashCommandService(configuration: saved, repository: InMemoryStashRepository()))

        #expect(store.configuration == saved)
    }

    private func runSQL(_ sql: String, at url: URL) throws {
        var handle: OpaquePointer?
        #expect(sqlite3_open(url.path, &handle) == SQLITE_OK)
        defer { sqlite3_close(handle) }
        #expect(sqlite3_exec(handle, sql, nil, nil, nil) == SQLITE_OK)
    }

    @Test
    func otherAccountsCannotOpenTheShelfFolder() throws {
        let url = makeURL()
        _ = try SQLiteStashRepository(databaseURL: url)

        let attributes = try FileManager.default.attributesOfItem(atPath: url.deletingLastPathComponent().path)
        #expect((attributes[.posixPermissions] as? NSNumber)?.intValue == 0o700)
    }
}
