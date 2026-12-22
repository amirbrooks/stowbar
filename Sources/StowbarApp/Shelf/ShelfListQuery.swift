import Foundation
import StowbarCore

enum ShelfScope: Hashable {
    case all
    case pinned
    case group(String)

    var title: String {
        switch self {
        case .all:
            return "All"
        case .pinned:
            return "Pinned"
        case .group(let name):
            return name
        }
    }

    func contains(_ item: StashItem) -> Bool {
        switch self {
        case .all:
            return true
        case .pinned:
            return item.isPinned
        case .group(let name):
            return item.groupName == name
        }
    }
}

enum ShelfItemSort: String, CaseIterable, Identifiable {
    case updated
    case created
    case title

    var id: String { rawValue }

    var title: String {
        switch self {
        case .updated:
            return "Updated"
        case .created:
            return "Created"
        case .title:
            return "Title"
        }
    }
}

struct ShelfSection: Identifiable, Equatable {
    let title: String
    let items: [StashItem]

    var id: String { title }
}

struct ShelfListQuery: Equatable {
    var searchText = ""
    var scope: ShelfScope = .all
    var sort: ShelfItemSort = .updated

    /// Pinned items first, then one section per group. A narrower scope is a single section.
    func sections(of items: [StashItem]) -> [ShelfSection] {
        let matches = apply(to: items)
        guard scope == .all else {
            return matches.isEmpty ? [] : [ShelfSection(title: scope.title, items: matches)]
        }

        let pinned = ShelfSection(title: ShelfScope.pinned.title, items: matches.filter(\.isPinned))
        let grouped = Dictionary(grouping: matches.filter { !$0.isPinned }, by: \.groupName)
        // Built from pairs, not names alone, so a group the user calls "Pinned" still has its own section.
        let rest = Self.groupNames(in: items).compactMap { name in
            grouped[name].map { ShelfSection(title: name == pinned.title ? "\(name) (group)" : name, items: $0) }
        }
        return (pinned.items.isEmpty ? [] : [pinned]) + rest
    }

    func apply(to items: [StashItem]) -> [StashItem] {
        items
            .filter(scope.contains)
            .filter(matchesSearch)
            .sorted(by: sortItems)
    }

    /// Prompts first and Unsorted last. Both are always offered, the rest exist while something is in them.
    static func groupNames(in items: [StashItem]) -> [String] {
        let custom = Set(items.map(\.groupName))
            .subtracting([StashItem.promptsGroup, StashItem.unsortedGroup])
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        return [StashItem.promptsGroup] + custom + [StashItem.unsortedGroup]
    }

    private func matchesSearch(_ item: StashItem) -> Bool {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return query.isEmpty
            || StashSearch.matches(item, query: query)
            || item.groupName.localizedCaseInsensitiveContains(query)
    }

    private func sortItems(_ lhs: StashItem, _ rhs: StashItem) -> Bool {
        switch sort {
        case .updated:
            if lhs.updatedAt == rhs.updatedAt {
                return lhs.createdAt > rhs.createdAt
            }
            return lhs.updatedAt > rhs.updatedAt
        case .created:
            if lhs.createdAt == rhs.createdAt {
                return lhs.updatedAt > rhs.updatedAt
            }
            return lhs.createdAt > rhs.createdAt
        case .title:
            let titleComparison = lhs.displayTitle.localizedStandardCompare(rhs.displayTitle)
            if titleComparison == .orderedSame {
                return lhs.updatedAt > rhs.updatedAt
            }
            return titleComparison == .orderedAscending
        }
    }
}
