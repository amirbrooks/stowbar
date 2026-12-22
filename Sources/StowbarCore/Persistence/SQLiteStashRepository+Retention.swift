import Foundation
import SQLite3

extension SQLiteStashRepository {
    public func enforceRetention(
        configuration: StashConfiguration,
        now: Date
    ) throws -> StashPruneResult {
        try queue.sync {
            defer { clearRemovedTextFromLog() }
            return try withTransaction {
                try expireArchivedItems(configuration: configuration, now: now)
                let items = try queryItems(sql: """
                    SELECT \(Self.itemColumns)
                    FROM stash_items
                    ORDER BY updated_at DESC, created_at DESC
                    """)
                let result = StashRules.prune(items: items, configuration: configuration, now: now)
                if !result.removals.isEmpty {
                    hasRemovedTextInLog = true
                }
                for removal in result.removals {
                    if removal.reason == .capacityOverflow {
                        try execute("""
                            INSERT OR REPLACE INTO archived_stash_items (
                                \(Self.itemColumns), normalized_text, archived_at, archive_reason
                            )
                            SELECT \(Self.itemColumns), normalized_text, ?1, 'capacity_overflow'
                            FROM stash_items WHERE id = ?2
                            """, bind: { [self] statement in
                                sqlite3_bind_double(statement, 1, now.timeIntervalSinceReferenceDate)
                                try bind(text: removal.itemID.uuidString, at: 2, into: statement)
                            })
                    }
                    try execute("DELETE FROM stash_items WHERE id = ?", bind: { [self] statement in
                        try bind(text: removal.itemID.uuidString, at: 1, into: statement)
                    })
                }
                return StashPruneResult(
                    keptItems: items.filter { !result.removedItemIDs.contains($0.id) },
                    removals: result.removals
                )
            }
        }
    }

    private func expireArchivedItems(configuration: StashConfiguration, now: Date) throws {
        guard configuration.expirationInterval != nil else {
            return
        }

        let expired = try queryArchivedItems(sql: """
            SELECT \(Self.itemColumns), archived_at, archive_reason
            FROM archived_stash_items
            """).filter { StashRules.isExpired($0.stashItem, configuration: configuration, now: now) }
        for item in expired {
            hasRemovedTextInLog = true
            try execute("DELETE FROM archived_stash_items WHERE id = ?", bind: { [self] statement in
                try bind(text: item.id.uuidString, at: 1, into: statement)
            })
        }
    }
}
