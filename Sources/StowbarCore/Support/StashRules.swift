import Foundation

public enum StashRules {
    /// SQLite text ends at a NUL, so anything after one would be lost.
    static func removingNULs(_ text: String) -> String {
        text.unicodeScalars.contains("\0") ? text.replacingOccurrences(of: "\0", with: "", options: .literal) : text
    }

    public static func normalize(_ text: String, trimWhitespace: Bool) -> String {
        guard trimWhitespace else {
            return text
        }

        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The text to store and copy back. Trims like `normalize`, but keeps the first line's
    /// indent in multiline text so code and nested lists paste as they were copied.
    public static func storedText(_ text: String, trimWhitespace: Bool) -> String {
        let normalized = normalize(text, trimWhitespace: trimWhitespace)
        guard trimWhitespace,
              normalized.contains(where: \.isNewline),
              let start = text.range(of: normalized)?.lowerBound
        else {
            return normalized
        }

        let indent = text[..<start].reversed().prefix { !$0.isNewline }
        return String(indent.reversed()) + normalized
    }

    static func isExpired(_ item: StashItem, configuration: StashConfiguration, now: Date) -> Bool {
        guard let expirationInterval = configuration.expirationInterval, !item.isProtectedFromCleanup else {
            return false
        }
        return now.timeIntervalSince(item.updatedAt) > expirationInterval
    }

    public static func prune(
        items: [StashItem],
        configuration: StashConfiguration,
        now: Date
    ) -> StashPruneResult {
        var removals: [StashPruneRemoval] = []
        var filteredByExpiry: [StashItem] = []

        for item in items {
            if isExpired(item, configuration: configuration, now: now) {
                removals.append(StashPruneRemoval(itemID: item.id, reason: .expired))
            } else {
                filteredByExpiry.append(item)
            }
        }

        let maxUnpinnedItems = max(configuration.maxItems, 0)
        var kept: [StashItem] = []
        var unpinnedCount = 0

        for item in filteredByExpiry {
            let normalizedText = normalize(item.text, trimWhitespace: configuration.trimWhitespace)
            guard !normalizedText.isEmpty else {
                removals.append(StashPruneRemoval(itemID: item.id, reason: .emptyText))
                continue
            }

            // Compares bytes, as SQLite does. Swift's == also matches differently encoded accents, which would delete one.
            if let existingIndex = kept.firstIndex(where: {
                normalize($0.text, trimWhitespace: configuration.trimWhitespace).utf8.elementsEqual(normalizedText.utf8)
            }) {
                if item.isPinned {
                    kept[existingIndex].isPinned = true
                }
                if item.updatedAt > kept[existingIndex].updatedAt {
                    kept[existingIndex].updatedAt = item.updatedAt
                }
                removals.append(StashPruneRemoval(itemID: item.id, reason: .duplicateText))
                continue
            }

            if item.isProtectedFromCleanup {
                kept.append(item)
                continue
            }

            guard unpinnedCount < maxUnpinnedItems else {
                removals.append(StashPruneRemoval(itemID: item.id, reason: .capacityOverflow))
                continue
            }

            kept.append(item)
            unpinnedCount += 1
        }

        return StashPruneResult(
            keptItems: kept,
            removals: Array(Set(removals))
        )
    }
}

public struct StashPruneRemoval: Hashable, Sendable {
    public let itemID: StashItem.ID
    public let reason: StashPruneRemovalReason

    public init(itemID: StashItem.ID, reason: StashPruneRemovalReason) {
        self.itemID = itemID
        self.reason = reason
    }
}

public enum StashPruneRemovalReason: String, Sendable {
    case capacityOverflow
    case duplicateText
    case emptyText
    case expired
}

public struct StashPruneResult: Sendable {
    public let keptItems: [StashItem]
    public let removals: [StashPruneRemoval]

    public init(keptItems: [StashItem], removals: [StashPruneRemoval]) {
        self.keptItems = keptItems
        self.removals = removals
    }

    public var removedItemIDs: [StashItem.ID] {
        removals.map(\.itemID)
    }

    public var archivedItemIDs: [StashItem.ID] {
        removals
            .filter { $0.reason == .capacityOverflow }
            .map(\.itemID)
    }

    public var hardDeletedItemIDs: [StashItem.ID] {
        removals
            .filter { $0.reason != .capacityOverflow }
            .map(\.itemID)
    }
}
