import Foundation
import SQLite3

// All database access is funneled through a private serial queue around one connection handle.
public final class SQLiteStashRepository: StashRepository, @unchecked Sendable {
    public let storageKind = "sqlite"
    public let storagePath: String?

    static let itemColumns = """
        id, text, is_pinned, kind, tags_json, pin_slot, is_floating, created_at, updated_at, \
        title, use_count, last_used_at, group_name
        """

    let queue = DispatchQueue(label: "com.amirbrooks.stowbar.sqlite")
    private let databaseURL: URL
    var database: OpaquePointer?
    /// True until text removed from the shelf has also left the write-ahead log. Starts true to clear up after earlier runs.
    var hasRemovedTextInLog = true

    public init(databaseURL: URL) throws {
        self.databaseURL = databaseURL
        self.storagePath = databaseURL.path

        try FileManager.default.createDirectory(
            at: databaseURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        // Keeps the shelf private even if the folders above it are opened up.
        try? FileManager.default.setAttributes(
            [.posixPermissions: 0o700],
            ofItemAtPath: databaseURL.deletingLastPathComponent().path
        )

        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_CREATE | SQLITE_OPEN_READWRITE | SQLITE_OPEN_FULLMUTEX
        let code = sqlite3_open_v2(databaseURL.path, &handle, flags, nil)

        guard code == SQLITE_OK, let handle else {
            let message = handle.map { String(cString: sqlite3_errmsg($0)) } ?? "Unable to open database."
            sqlite3_close(handle)
            throw SQLiteRepositoryError.openFailed(message)
        }

        self.database = handle
        // Before anything else, so opening waits for the app or another stowbarctl instead of failing.
        sqlite3_busy_timeout(handle, 3000)

        do {
            try enableWriteAheadLog()
            try executeScript("""
            PRAGMA synchronous = NORMAL;
            PRAGMA secure_delete = ON;
            CREATE TABLE IF NOT EXISTS stash_items (
                id TEXT PRIMARY KEY NOT NULL,
                text TEXT NOT NULL,
                normalized_text TEXT NOT NULL UNIQUE,
                is_pinned INTEGER NOT NULL DEFAULT 0,
                kind TEXT NOT NULL DEFAULT 'clip',
                tags_json TEXT NOT NULL DEFAULT '[]',
                pin_slot INTEGER,
                is_floating INTEGER NOT NULL DEFAULT 0,
                created_at REAL NOT NULL,
                updated_at REAL NOT NULL
            );
            CREATE INDEX IF NOT EXISTS idx_stash_items_updated_at
            ON stash_items(updated_at DESC, created_at DESC);
            CREATE TABLE IF NOT EXISTS archived_stash_items (
                id TEXT PRIMARY KEY NOT NULL,
                text TEXT NOT NULL,
                normalized_text TEXT NOT NULL,
                is_pinned INTEGER NOT NULL DEFAULT 0,
                kind TEXT NOT NULL DEFAULT 'clip',
                tags_json TEXT NOT NULL DEFAULT '[]',
                pin_slot INTEGER,
                is_floating INTEGER NOT NULL DEFAULT 0,
                created_at REAL NOT NULL,
                updated_at REAL NOT NULL,
                archived_at REAL NOT NULL,
                archive_reason TEXT NOT NULL
            );
            CREATE INDEX IF NOT EXISTS idx_archived_stash_items_archived_at
            ON archived_stash_items(archived_at DESC, updated_at DESC);
            """)
            try migrateMetadataColumnsIfNeeded()
            removeTextLeftByOlderVersions()
        } catch {
            sqlite3_close(handle)
            self.database = nil
            throw error
        }
    }

    deinit {
        if let database {
            sqlite3_close(database)
        }
    }

    public static func live() throws -> SQLiteStashRepository {
        try SQLiteStashRepository(databaseURL: StashLocations.databaseURL())
    }

    public func listItems() throws -> [StashItem] {
        try queue.sync {
            try queryItems(
                sql: """
                SELECT \(Self.itemColumns)
                FROM stash_items
                ORDER BY updated_at DESC, created_at DESC
                """
            )
        }
    }

    public func item(withID itemID: StashItem.ID) throws -> StashItem? {
        try queue.sync {
            try itemLocked(id: itemID)
        }
    }

    public func listArchivedItems(limit: Int? = nil) throws -> [ArchivedStashItem] {
        let limitClause = limit.map { " LIMIT \(max($0, 0))" } ?? ""
        return try queue.sync {
            try queryArchivedItems(
                sql: """
                SELECT \(Self.itemColumns), archived_at, archive_reason
                FROM archived_stash_items
                ORDER BY archived_at DESC, updated_at DESC
                \(limitClause)
                """
            )
        }
    }

    public func archivedItem(withID itemID: StashItem.ID) throws -> ArchivedStashItem? {
        try queue.sync {
            try queryArchivedItem(
                sql: """
                SELECT \(Self.itemColumns), archived_at, archive_reason
                FROM archived_stash_items
                WHERE id = ?
                LIMIT 1
                """,
                bind: { [self] statement in
                    try self.bind(text: itemID.uuidString, at: 1, into: statement)
                }
            )
        }
    }

    public func archivedItemCount() throws -> Int {
        try queue.sync {
            var statement: OpaquePointer?
            defer { sqlite3_finalize(statement) }

            try prepare(sql: "SELECT COUNT(*) FROM archived_stash_items", statement: &statement)
            guard sqlite3_step(statement) == SQLITE_ROW else {
                throw SQLiteRepositoryError.stepFailed(errorMessage())
            }

            return Int(sqlite3_column_int64(statement, 0))
        }
    }

    public func upsert(
        text: String,
        normalizedText: String,
        pin: Bool,
        now: Date
    ) throws -> StashItem {
        try queue.sync {
            try withTransaction {
                try upsertLocked(
                    text: text,
                    normalizedText: normalizedText,
                    pin: pin,
                    now: now
                )
            }
        }
    }

    public func setPinned(
        _ isPinned: Bool,
        for itemID: StashItem.ID,
        now: Date
    ) throws -> StashItem? {
        try queue.sync {
            try withTransaction {
                guard var item = try itemLocked(id: itemID) else {
                    return nil
                }

                item.isPinned = isPinned
                if !isPinned {
                    item.pinSlot = nil
                }
                item.updatedAt = now

                try execute(
                    """
                    UPDATE stash_items
                    SET is_pinned = ?, pin_slot = ?, updated_at = ?
                    WHERE id = ?
                    """,
                    bind: { [self] statement in
                        sqlite3_bind_int(statement, 1, isPinned ? 1 : 0)
                        if isPinned {
                            try self.bindNullableInt(item.pinSlot, at: 2, into: statement)
                        } else {
                            sqlite3_bind_null(statement, 2)
                        }
                        sqlite3_bind_double(statement, 3, now.timeIntervalSinceReferenceDate)
                        try self.bind(text: itemID.uuidString, at: 4, into: statement)
                    }
                )

                return item
            }
        }
    }

    public func updateText(
        itemID: StashItem.ID,
        text: String,
        normalizedText: String,
        now: Date
    ) throws -> StashItem? {
        try queue.sync {
            try withTransaction {
                guard var item = try itemLocked(id: itemID) else {
                    return nil
                }

                if let duplicate = try duplicateLocked(normalizedText: normalizedText, excluding: itemID) {
                    throw StashMutationError.duplicateText(existingID: duplicate.id)
                }

                item.text = text
                item.updatedAt = now
                hasRemovedTextInLog = true

                try execute(
                    """
                    UPDATE stash_items
                    SET text = ?, normalized_text = ?, updated_at = ?
                    WHERE id = ?
                    """,
                    bind: { [self] statement in
                        try self.bind(text: text, at: 1, into: statement)
                        try self.bind(text: normalizedText, at: 2, into: statement)
                        sqlite3_bind_double(statement, 3, now.timeIntervalSinceReferenceDate)
                        try self.bind(text: itemID.uuidString, at: 4, into: statement)
                    }
                )

                return item
            }
        }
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
        try queue.sync {
            try withTransaction {
                guard var item = try itemLocked(id: itemID) else {
                    return nil
                }

                if title != nil || group != nil || tags != nil {
                    hasRemovedTextInLog = true
                }
                if let title {
                    item.title = StashItem.normalizedTitle(title)
                }
                if let kind {
                    item.kind = kind
                }
                if let group {
                    item.group = StashItem.normalizedGroup(group)
                }
                if let tags {
                    item.tags = StashItem.normalizedTags(tags)
                }
                if let pinSlot {
                    item.pinSlot = Self.normalizedPinSlot(pinSlot)
                    item.isPinned = true
                    try clearPinSlotLocked(item.pinSlot, except: itemID)
                }
                if let isFloating {
                    item.isFloating = isFloating
                }
                item.updatedAt = now

                try execute(
                    """
                    UPDATE stash_items
                    SET kind = ?, tags_json = ?, is_pinned = ?, pin_slot = ?, is_floating = ?, updated_at = ?,
                        title = ?, group_name = ?
                    WHERE id = ?
                    """,
                    bind: { [self] statement in
                        try self.bind(text: item.kind.rawValue, at: 1, into: statement)
                        try self.bind(text: Self.encodeTags(item.tags), at: 2, into: statement)
                        sqlite3_bind_int(statement, 3, item.isPinned ? 1 : 0)
                        try self.bindNullableInt(item.pinSlot, at: 4, into: statement)
                        sqlite3_bind_int(statement, 5, item.isFloating ? 1 : 0)
                        sqlite3_bind_double(statement, 6, now.timeIntervalSinceReferenceDate)
                        try self.bindNullableText(item.title, at: 7, into: statement)
                        try self.bindNullableText(item.group, at: 8, into: statement)
                        try self.bind(text: itemID.uuidString, at: 9, into: statement)
                    }
                )

                return item
            }
        }
    }

    public func recordUse(itemID: StashItem.ID, now: Date) throws -> StashItem? {
        try queue.sync {
            try withTransaction {
                try execute(
                    "UPDATE stash_items SET use_count = use_count + 1, last_used_at = ? WHERE id = ?",
                    bind: { [self] statement in
                        sqlite3_bind_double(statement, 1, now.timeIntervalSinceReferenceDate)
                        try self.bind(text: itemID.uuidString, at: 2, into: statement)
                    }
                )
                return try itemLocked(id: itemID)
            }
        }
    }

    public func delete(itemID: StashItem.ID) throws -> Bool {
        try deleteRow(itemID, from: "stash_items")
    }

    public func deleteArchivedItem(itemID: StashItem.ID) throws -> Bool {
        try deleteRow(itemID, from: "archived_stash_items")
    }

    private func deleteRow(_ itemID: StashItem.ID, from table: String) throws -> Bool {
        try queue.sync {
            try execute("DELETE FROM \(table) WHERE id = ?", bind: { [self] statement in
                try self.bind(text: itemID.uuidString, at: 1, into: statement)
            })
            let wasDeleted = sqlite3_changes(try databaseHandle()) > 0
            if wasDeleted {
                hasRemovedTextInLog = true
                clearRemovedTextFromLog()
            }
            return wasDeleted
        }
    }

    public func clearRemovedText() throws {
        queue.sync {
            hasRemovedTextInLog = true
            clearRemovedTextFromLog()
        }
    }

    public func clearArchive() throws -> Int {
        try queue.sync {
            // A condition, so SQLite counts the rows instead of truncating the table.
            try execute("DELETE FROM archived_stash_items WHERE 1")
            let removedCount = Int(sqlite3_changes(try databaseHandle()))
            hasRemovedTextInLog = true
            clearRemovedTextFromLog()
            return removedCount
        }
    }

    public func insert(_ item: StashItem, normalizedText: String) throws {
        try queue.sync {
            try withTransaction {
                if let duplicate = try duplicateLocked(normalizedText: normalizedText, excluding: item.id) {
                    throw StashMutationError.duplicateText(existingID: duplicate.id)
                }
                try clearPinSlotLocked(item.pinSlot, except: item.id)
                try insertLocked(item, normalizedText: normalizedText)
            }
        }
    }

    public func restoreArchivedItem(itemID: StashItem.ID, now: Date) throws -> StashItem? {
        try queue.sync {
            try withTransaction {
                guard var item = try queryArchivedItem(
                    sql: """
                    SELECT \(Self.itemColumns), archived_at, archive_reason
                    FROM archived_stash_items
                    WHERE id = ?
                    LIMIT 1
                    """,
                    bind: { [self] statement in
                        try self.bind(text: itemID.uuidString, at: 1, into: statement)
                    }
                )?.stashItem else {
                    return nil
                }

                let normalizedText = StashRules.normalize(item.text, trimWhitespace: true)
                if let duplicate = try duplicateLocked(normalizedText: normalizedText, excluding: itemID) {
                    throw StashMutationError.duplicateText(existingID: duplicate.id)
                }

                try execute(
                    """
                    DELETE FROM stash_items
                    WHERE id = ?
                    """,
                    bind: { [self] statement in
                        try self.bind(text: itemID.uuidString, at: 1, into: statement)
                    }
                )

                item.updatedAt = now
                try insertLocked(item, normalizedText: normalizedText)
                try execute(
                    """
                    DELETE FROM archived_stash_items
                    WHERE id = ?
                    """,
                    bind: { [self] statement in
                        try self.bind(text: itemID.uuidString, at: 1, into: statement)
                    }
                )

                return item
            }
        }
    }

    public func clearUnpinned() throws -> Int {
        try queue.sync {
            hasRemovedTextInLog = true
            defer { clearRemovedTextFromLog() }
            return try withTransaction {
                let removable = try queryItems(sql: "SELECT \(Self.itemColumns) FROM stash_items")
                    .filter { !$0.isProtectedFromCleanup }
                for item in removable {
                    try execute("DELETE FROM stash_items WHERE id = ?", bind: { [self] statement in
                        try bind(text: item.id.uuidString, at: 1, into: statement)
                    })
                }
                return removable.count
            }
        }
    }

    func upsertLocked(
        text: String,
        normalizedText: String,
        pin: Bool,
        now: Date
    ) throws -> StashItem {
        if var existing = try queryItem(
            sql: """
            SELECT \(Self.itemColumns)
            FROM stash_items
            WHERE normalized_text = ?
            LIMIT 1
            """,
            bind: { [self] statement in
                try self.bind(text: normalizedText, at: 1, into: statement)
            }
        ) {
            if existing.text != text {
                hasRemovedTextInLog = true
            }
            existing.text = text
            existing.isPinned = existing.isPinned || pin
            existing.updatedAt = now

            try execute(
                """
                UPDATE stash_items
                SET text = ?, is_pinned = ?, updated_at = ?
                WHERE id = ?
                """,
                bind: { [self] statement in
                    try self.bind(text: text, at: 1, into: statement)
                    sqlite3_bind_int(statement, 2, existing.isPinned ? 1 : 0)
                    sqlite3_bind_double(statement, 3, now.timeIntervalSinceReferenceDate)
                    try self.bind(text: existing.id.uuidString, at: 4, into: statement)
                }
            )

            return existing
        }

        let item = StashItem(
            text: text,
            isPinned: pin,
            createdAt: now,
            updatedAt: now
        )

        try insertLocked(item, normalizedText: normalizedText)

        return item
    }

    private func itemLocked(id itemID: StashItem.ID) throws -> StashItem? {
        try queryItem(
            sql: "SELECT \(Self.itemColumns) FROM stash_items WHERE id = ? LIMIT 1",
            bind: { [self] statement in
                try self.bind(text: itemID.uuidString, at: 1, into: statement)
            }
        )
    }

    private func duplicateLocked(normalizedText: String, excluding itemID: StashItem.ID) throws -> StashItem? {
        try queryItem(
            sql: "SELECT \(Self.itemColumns) FROM stash_items WHERE normalized_text = ? AND id != ? LIMIT 1",
            bind: { [self] statement in
                try self.bind(text: normalizedText, at: 1, into: statement)
                try self.bind(text: itemID.uuidString, at: 2, into: statement)
            }
        )
    }

    /// Binds values in `itemColumns` order, then the search key.
    private func insertLocked(_ item: StashItem, normalizedText: String) throws {
        try execute(
            """
            INSERT INTO stash_items (\(Self.itemColumns), normalized_text)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            bind: { [self] statement in
                try self.bind(text: item.id.uuidString, at: 1, into: statement)
                try self.bind(text: item.text, at: 2, into: statement)
                sqlite3_bind_int(statement, 3, item.isPinned ? 1 : 0)
                try self.bind(text: item.kind.rawValue, at: 4, into: statement)
                try self.bind(text: Self.encodeTags(item.tags), at: 5, into: statement)
                try self.bindNullableInt(item.pinSlot, at: 6, into: statement)
                sqlite3_bind_int(statement, 7, item.isFloating ? 1 : 0)
                sqlite3_bind_double(statement, 8, item.createdAt.timeIntervalSinceReferenceDate)
                sqlite3_bind_double(statement, 9, item.updatedAt.timeIntervalSinceReferenceDate)
                try self.bindNullableText(item.title, at: 10, into: statement)
                try self.bindNullableInt(item.useCount, at: 11, into: statement)
                try self.bindNullableDate(item.lastUsedAt, at: 12, into: statement)
                try self.bindNullableText(item.group, at: 13, into: statement)
                try self.bind(text: normalizedText, at: 14, into: statement)
            }
        )
    }

    private func migrateMetadataColumnsIfNeeded() throws {
        try addColumnIfMissing("stash_items", name: "kind", definition: "TEXT NOT NULL DEFAULT 'clip'")
        try addColumnIfMissing("stash_items", name: "tags_json", definition: "TEXT NOT NULL DEFAULT '[]'")
        try addColumnIfMissing("stash_items", name: "pin_slot", definition: "INTEGER")
        try addColumnIfMissing("stash_items", name: "is_floating", definition: "INTEGER NOT NULL DEFAULT 0")
        try addColumnIfMissing("archived_stash_items", name: "kind", definition: "TEXT NOT NULL DEFAULT 'clip'")
        try addColumnIfMissing("archived_stash_items", name: "tags_json", definition: "TEXT NOT NULL DEFAULT '[]'")
        try addColumnIfMissing("archived_stash_items", name: "pin_slot", definition: "INTEGER")
        try addColumnIfMissing("archived_stash_items", name: "is_floating", definition: "INTEGER NOT NULL DEFAULT 0")
        for table in ["stash_items", "archived_stash_items"] {
            try addColumnIfMissing(table, name: "title", definition: "TEXT")
            try addColumnIfMissing(table, name: "use_count", definition: "INTEGER NOT NULL DEFAULT 0")
            try addColumnIfMissing(table, name: "last_used_at", definition: "REAL")
            try addColumnIfMissing(table, name: "group_name", definition: "TEXT")
        }
    }

    /// Versions before 0.3.0 left deleted text in the file's unused space. Rebuilding the file drops it. If another
    /// process is busy with the shelf, the next launch tries again.
    private func removeTextLeftByOlderVersions() {
        guard (try? userVersion()) == 0, (try? execute("VACUUM")) != nil else {
            return
        }

        try? execute("PRAGMA user_version = 1")
        clearRemovedTextFromLog()
    }

    private func userVersion() throws -> Int32 {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }

        try prepare(sql: "PRAGMA user_version", statement: &statement)
        guard sqlite3_step(statement) == SQLITE_ROW else {
            throw SQLiteRepositoryError.stepFailed(errorMessage())
        }
        return sqlite3_column_int(statement, 0)
    }

    private func addColumnIfMissing(_ table: String, name: String, definition: String) throws {
        guard try !hasColumn(name, in: table) else {
            return
        }

        // The app and stowbarctl can open an old database at the same moment, so look again once this one holds the write lock.
        try withTransaction {
            if try !hasColumn(name, in: table) {
                try execute("ALTER TABLE \(table) ADD COLUMN \(name) \(definition)")
            }
        }
    }

    private func hasColumn(_ name: String, in table: String) throws -> Bool {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }

        try prepare(sql: "PRAGMA table_info(\(table))", statement: &statement)
        while sqlite3_step(statement) == SQLITE_ROW {
            if let rawName = sqlite3_column_text(statement, 1), String(cString: rawName) == name {
                return true
            }
        }
        return false
    }

    private func clearPinSlotLocked(_ pinSlot: Int?, except itemID: StashItem.ID) throws {
        guard let pinSlot else {
            return
        }

        try execute(
            """
            UPDATE stash_items
            SET pin_slot = NULL
            WHERE pin_slot = ? AND id != ?
            """,
            bind: { [self] statement in
                sqlite3_bind_int(statement, 1, Int32(pinSlot))
                try self.bind(text: itemID.uuidString, at: 2, into: statement)
            }
        )
    }

    private static func normalizedPinSlot(_ slot: Int) -> Int? {
        (1...9).contains(slot) ? slot : nil
    }

    static func encodeTags(_ tags: [String]) -> String {
        guard
            let data = try? JSONEncoder().encode(tags),
            let string = String(data: data, encoding: .utf8)
        else {
            return "[]"
        }

        return string
    }
}
