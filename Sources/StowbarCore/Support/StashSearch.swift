import Foundation

/// Ranks items for the picker. Every search word must match, titles count most,
/// and items copied often or recently break ties.
public enum StashSearch {
    public static func rank(_ items: [StashItem], query: String, now: Date = .now) -> [StashItem] {
        let words = words(in: query)

        return items
            .compactMap { item -> (item: StashItem, match: Double, usage: Double)? in
                guard let match = matchScore(item, words: words) else {
                    return nil
                }
                return (item, match, usageScore(item, now: now))
            }
            .sorted { lhs, rhs in
                let lhsScore = lhs.match + lhs.usage
                let rhsScore = rhs.match + rhs.usage
                if lhsScore != rhsScore {
                    return lhsScore > rhsScore
                }
                if lhs.item.updatedAt != rhs.item.updatedAt {
                    return lhs.item.updatedAt > rhs.item.updatedAt
                }
                return lhs.item.id.uuidString < rhs.item.id.uuidString
            }
            .map(\.item)
    }

    public static func matches(_ item: StashItem, query: String) -> Bool {
        matchScore(item, words: words(in: query)) != nil
    }

    /// Always below 20, the gap between match levels, so habit never outranks a better match.
    static func usageScore(_ item: StashItem, now: Date) -> Double {
        guard item.useCount > 0, let lastUsedAt = item.lastUsedAt else {
            return 0
        }

        let days = max(now.timeIntervalSince(lastUsedAt), 0) / 86_400
        let frequency = Double(min(item.useCount, 20)) / 20
        let recency = pow(0.5, days / 14)
        return 19 * recency * (0.5 + 0.5 * frequency)
    }

    private static func words(in query: String) -> [String] {
        query.split(whereSeparator: \.isWhitespace).map(String.init)
    }

    private static func matchScore(_ item: StashItem, words: [String]) -> Double? {
        guard !words.isEmpty else {
            return 0
        }

        var total = 0.0
        for word in words {
            guard let score = matchScore(item, word: word) else {
                return nil
            }
            total += score
        }
        return total
    }

    private static func matchScore(_ item: StashItem, word: String) -> Double? {
        if word.hasPrefix("#"), word.count > 1 {
            let tag = String(word.dropFirst())
            return item.tags.contains { starts($0, with: tag) } ? 80 : nil
        }

        let title = item.displayTitle
        if starts(title, with: word) {
            return 100
        }
        if item.tags.contains(where: { starts($0, with: word) }) {
            return 80
        }
        if title.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).contains(where: { starts(String($0), with: word) }) {
            return 80
        }
        if contains(title, word) {
            return 60
        }
        if contains(item.text, word) {
            return 40
        }
        return isInitialism(word, of: title) ? 20 : nil
    }

    /// Lets "crn" find "Client release notes".
    private static func isInitialism(_ word: String, of title: String) -> Bool {
        guard word.count > 1 else {
            return false
        }

        let initials = title
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .compactMap(\.first)
        return starts(String(initials), with: word)
    }

    private static func starts(_ value: String, with prefix: String) -> Bool {
        value.range(of: prefix, options: [.caseInsensitive, .diacriticInsensitive, .anchored]) != nil
    }

    private static func contains(_ value: String, _ part: String) -> Bool {
        value.range(of: part, options: [.caseInsensitive, .diacriticInsensitive]) != nil
    }
}
