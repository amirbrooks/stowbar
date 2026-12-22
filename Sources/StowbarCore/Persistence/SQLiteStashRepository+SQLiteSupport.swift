import Foundation
import SQLite3

// SQLite exposes SQLITE_TRANSIENT as an unsafe sentinel pointer rather than a typed Swift constant.
private let sqliteTransientDestructor = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

extension SQLiteStashRepository {
    func queryItems(
        sql: String,
        bind: ((OpaquePointer) throws -> Void)? = nil
    ) throws -> [StashItem] {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }

        try prepare(sql: sql, statement: &statement)

        if let bind, let statement {
            try bind(statement)
        }

        var items: [StashItem] = []
        guard let statement else {
            return items
        }

        var result = sqlite3_step(statement)
        while result == SQLITE_ROW {
            items.append(try makeItem(from: statement))
            result = sqlite3_step(statement)
        }

        guard result == SQLITE_DONE else {
            throw SQLiteRepositoryError.stepFailed(errorMessage())
        }

        return items
    }

    func queryItem(
        sql: String,
        bind: ((OpaquePointer) throws -> Void)? = nil
    ) throws -> StashItem? {
        try queryItems(sql: sql, bind: bind).first
    }

    func queryArchivedItems(
        sql: String,
        bind: ((OpaquePointer) throws -> Void)? = nil
    ) throws -> [ArchivedStashItem] {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }

        try prepare(sql: sql, statement: &statement)

        if let bind, let statement {
            try bind(statement)
        }

        var items: [ArchivedStashItem] = []
        guard let statement else {
            return items
        }

        var result = sqlite3_step(statement)
        while result == SQLITE_ROW {
            items.append(try makeArchivedItem(from: statement))
            result = sqlite3_step(statement)
        }

        guard result == SQLITE_DONE else {
            throw SQLiteRepositoryError.stepFailed(errorMessage())
        }

        return items
    }

    func queryArchivedItem(
        sql: String,
        bind: ((OpaquePointer) throws -> Void)? = nil
    ) throws -> ArchivedStashItem? {
        try queryArchivedItems(sql: sql, bind: bind).first
    }

    func execute(
        _ sql: String,
        bind: ((OpaquePointer) throws -> Void)? = nil
    ) throws {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }

        try prepare(sql: sql, statement: &statement)

        if let bind, let statement {
            try bind(statement)
        }

        let result = sqlite3_step(statement)
        guard result == SQLITE_DONE || result == SQLITE_ROW else {
            throw SQLiteRepositoryError.stepFailed(errorMessage())
        }
    }

    func executeScript(_ sql: String) throws {
        var errorPointer: UnsafeMutablePointer<CChar>?
        let result = sqlite3_exec(try databaseHandle(), sql, nil, nil, &errorPointer)

        if let errorPointer {
            let message = String(cString: errorPointer)
            sqlite3_free(errorPointer)
            throw SQLiteRepositoryError.stepFailed(message)
        }

        guard result == SQLITE_OK else {
            throw SQLiteRepositoryError.stepFailed(errorMessage())
        }
    }

    /// SQLite doesn't wait its turn for this one step, so a brand-new shelf opened twice at once needs another try.
    func enableWriteAheadLog() throws {
        let deadline = Date.now.addingTimeInterval(3)
        while true {
            do {
                return try executeScript("PRAGMA journal_mode = WAL")
            } catch {
                guard sqlite3_errcode(try databaseHandle()) & 0xFF == SQLITE_BUSY, .now < deadline else {
                    throw error
                }
                usleep(20_000)
            }
        }
    }

    /// Deleted text lingers in the log until it is written back and cut. If another process is reading, the next cleanup retries.
    func clearRemovedTextFromLog() {
        guard hasRemovedTextInLog, let database else {
            return
        }

        sqlite3_busy_timeout(database, 100)
        defer { sqlite3_busy_timeout(database, 3000) }
        if sqlite3_wal_checkpoint_v2(database, nil, SQLITE_CHECKPOINT_TRUNCATE, nil, nil) == SQLITE_OK {
            hasRemovedTextInLog = false
        }
    }

    func prepare(sql: String, statement: inout OpaquePointer?) throws {
        let result = sqlite3_prepare_v2(try databaseHandle(), sql, -1, &statement, nil)
        guard result == SQLITE_OK else {
            throw SQLiteRepositoryError.prepareFailed(errorMessage())
        }
    }

    func bind(text: String, at index: Int32, into statement: OpaquePointer) throws {
        let result = sqlite3_bind_text(statement, index, text, -1, sqliteTransientDestructor)
        guard result == SQLITE_OK else {
            throw SQLiteRepositoryError.bindFailed(errorMessage())
        }
    }

    func bindNullableText(_ value: String?, at index: Int32, into statement: OpaquePointer) throws {
        guard let value else {
            guard sqlite3_bind_null(statement, index) == SQLITE_OK else {
                throw SQLiteRepositoryError.bindFailed(errorMessage())
            }
            return
        }

        try bind(text: value, at: index, into: statement)
    }

    func bindNullableDate(_ value: Date?, at index: Int32, into statement: OpaquePointer) throws {
        let result = value.map { sqlite3_bind_double(statement, index, $0.timeIntervalSinceReferenceDate) }
            ?? sqlite3_bind_null(statement, index)
        guard result == SQLITE_OK else {
            throw SQLiteRepositoryError.bindFailed(errorMessage())
        }
    }

    func bindNullableInt(_ value: Int?, at index: Int32, into statement: OpaquePointer) throws {
        let result: Int32
        if let value {
            result = sqlite3_bind_int(statement, index, Int32(value))
        } else {
            result = sqlite3_bind_null(statement, index)
        }

        guard result == SQLITE_OK else {
            throw SQLiteRepositoryError.bindFailed(errorMessage())
        }
    }

    func makeItem(from statement: OpaquePointer) throws -> StashItem {
        guard
            let rawID = sqlite3_column_text(statement, 0),
            let id = UUID(uuidString: String(cString: rawID)),
            let rawText = sqlite3_column_text(statement, 1)
        else {
            throw SQLiteRepositoryError.decodeFailed("Unable to decode stored stash item.")
        }

        return StashItem(
            id: id,
            text: String(cString: rawText),
            title: sqlite3_column_text(statement, 9).map { String(cString: $0) },
            isPinned: sqlite3_column_int(statement, 2) != 0,
            kind: decodeKind(from: statement, column: 3),
            group: sqlite3_column_text(statement, 12).map { String(cString: $0) },
            tags: decodeTags(from: statement, column: 4),
            pinSlot: decodeOptionalInt(from: statement, column: 5),
            isFloating: sqlite3_column_int(statement, 6) != 0,
            createdAt: Date(timeIntervalSinceReferenceDate: sqlite3_column_double(statement, 7)),
            updatedAt: Date(timeIntervalSinceReferenceDate: sqlite3_column_double(statement, 8)),
            useCount: Int(sqlite3_column_int64(statement, 10)),
            lastUsedAt: decodeOptionalDate(from: statement, column: 11)
        )
    }

    /// Reads `itemColumns`, followed by archived_at and archive_reason.
    func makeArchivedItem(from statement: OpaquePointer) throws -> ArchivedStashItem {
        guard let rawReason = sqlite3_column_text(statement, 14) else {
            throw SQLiteRepositoryError.decodeFailed("Unable to decode archived stash item.")
        }

        return ArchivedStashItem(
            item: try makeItem(from: statement),
            archivedAt: Date(timeIntervalSinceReferenceDate: sqlite3_column_double(statement, 13)),
            archiveReason: String(cString: rawReason)
        )
    }

    private func decodeKind(from statement: OpaquePointer, column: Int32) -> StashItemKind {
        guard let rawKind = sqlite3_column_text(statement, column) else {
            return .clip
        }

        return StashItemKind(rawValue: String(cString: rawKind)) ?? .clip
    }

    private func decodeTags(from statement: OpaquePointer, column: Int32) -> [String] {
        guard
            let rawTags = sqlite3_column_text(statement, column),
            let data = String(cString: rawTags).data(using: .utf8),
            let tags = try? JSONDecoder().decode([String].self, from: data)
        else {
            return []
        }

        return tags
    }

    private func decodeOptionalInt(from statement: OpaquePointer, column: Int32) -> Int? {
        guard sqlite3_column_type(statement, column) != SQLITE_NULL else {
            return nil
        }

        return Int(sqlite3_column_int(statement, column))
    }

    private func decodeOptionalDate(from statement: OpaquePointer, column: Int32) -> Date? {
        guard sqlite3_column_type(statement, column) != SQLITE_NULL else {
            return nil
        }

        return Date(timeIntervalSinceReferenceDate: sqlite3_column_double(statement, column))
    }

    func withTransaction<T>(_ block: () throws -> T) throws -> T {
        try execute("BEGIN IMMEDIATE TRANSACTION")
        do {
            let value = try block()
            try execute("COMMIT TRANSACTION")
            return value
        } catch {
            try? execute("ROLLBACK TRANSACTION")
            throw error
        }
    }

    func databaseHandle() throws -> OpaquePointer {
        guard let database else {
            throw SQLiteRepositoryError.connectionClosed
        }
        return database
    }

    func errorMessage() -> String {
        guard let database else {
            return "Database connection is unavailable."
        }

        return String(cString: sqlite3_errmsg(database))
    }
}

enum SQLiteRepositoryError: LocalizedError {
    case openFailed(String)
    case prepareFailed(String)
    case bindFailed(String)
    case stepFailed(String)
    case decodeFailed(String)
    case connectionClosed

    var errorDescription: String? {
        switch self {
        case .openFailed(let message),
             .prepareFailed(let message),
             .bindFailed(let message),
             .stepFailed(let message),
             .decodeFailed(let message):
            return message
        case .connectionClosed:
            return "Database connection is closed."
        }
    }
}
