import Foundation

public enum StashItemKind: String, CaseIterable, Codable, Hashable, Sendable {
    case clip
    case prompt
    case example
    case note

    public var title: String {
        switch self {
        case .clip:
            return "Clips"
        case .prompt:
            return "Prompts"
        case .example:
            return "Examples"
        case .note:
            return "Notes"
        }
    }
}

public struct StashItem: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public var text: String
    /// A name the user chose. When it is nil the first line of the text stands in.
    public var title: String?
    public var isPinned: Bool
    public var kind: StashItemKind
    /// The section the user filed this under. When it is nil, `groupName` works one out from the kind and tags.
    public var group: String?
    public var tags: [String]
    public var pinSlot: Int?
    public var isFloating: Bool
    public let createdAt: Date
    public var updatedAt: Date
    public var useCount: Int
    public var lastUsedAt: Date?

    private enum CodingKeys: String, CodingKey {
        case id
        case text
        case title
        case isPinned
        case kind
        case group
        case tags
        case pinSlot
        case isFloating
        case createdAt
        case updatedAt
        case useCount
        case lastUsedAt
    }

    public init(
        id: UUID = UUID(),
        text: String,
        title: String? = nil,
        isPinned: Bool = false,
        kind: StashItemKind = .clip,
        group: String? = nil,
        tags: [String] = [],
        pinSlot: Int? = nil,
        isFloating: Bool = false,
        createdAt: Date = .now,
        updatedAt: Date = .now,
        useCount: Int = 0,
        lastUsedAt: Date? = nil
    ) {
        self.id = id
        self.text = text
        self.title = Self.normalizedTitle(title)
        self.isPinned = isPinned
        self.kind = kind
        self.group = Self.normalizedGroup(group)
        self.tags = Self.normalizedTags(tags)
        self.pinSlot = pinSlot
        self.isFloating = isFloating
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.useCount = max(useCount, 0)
        self.lastUsedAt = lastUsedAt
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(UUID.self, forKey: .id)
        self.text = try container.decode(String.self, forKey: .text)
        self.title = Self.normalizedTitle(try container.decodeIfPresent(String.self, forKey: .title))
        self.isPinned = try container.decode(Bool.self, forKey: .isPinned)
        self.kind = try container.decodeIfPresent(StashItemKind.self, forKey: .kind) ?? .clip
        self.group = Self.normalizedGroup(try container.decodeIfPresent(String.self, forKey: .group))
        self.tags = Self.normalizedTags(try container.decodeIfPresent([String].self, forKey: .tags) ?? [])
        self.pinSlot = try container.decodeIfPresent(Int.self, forKey: .pinSlot)
        self.isFloating = try container.decodeIfPresent(Bool.self, forKey: .isFloating) ?? false
        self.createdAt = try container.decode(Date.self, forKey: .createdAt)
        self.updatedAt = try container.decode(Date.self, forKey: .updatedAt)
        self.useCount = max(try container.decodeIfPresent(Int.self, forKey: .useCount) ?? 0, 0)
        self.lastUsedAt = try container.decodeIfPresent(Date.self, forKey: .lastUsedAt)
    }

    public static let promptsGroup = "Prompts"
    public static let unsortedGroup = "Unsorted"

    public var groupName: String {
        if let group {
            return group
        }

        switch kind {
        case .prompt:
            return Self.promptsGroup
        case .example, .note, .clip:
            if let tag = tags.first {
                return Self.normalizedGroup(tag.prefix(1).uppercased() + tag.dropFirst()) ?? Self.unsortedGroup
            }
            return kind == .clip ? Self.unsortedGroup : kind.title
        }
    }

    /// Whether the prompt picker offers it.
    public var isPrompt: Bool {
        kind == .prompt || groupName == Self.promptsGroup
    }

    /// Only what the shelf shows as Unsorted can be expired, archived for space, or bulk-deleted.
    public var isProtectedFromCleanup: Bool {
        isPinned || kind == .prompt || groupName != Self.unsortedGroup
    }

    public var displayTitle: String {
        if let title {
            return title
        }

        let firstLine = titleLineIndex.map {
            textLines[$0].trimmingCharacters(in: .whitespacesAndNewlines)
                .replacing(/^#{1,6} +/, with: "")
        }

        if let firstLine, !firstLine.isEmpty {
            return String(firstLine.prefix(48))
        }

        return "Untitled Stash"
    }

    public var displayBody: String? {
        if title != nil {
            let body = text.trimmingCharacters(in: .whitespacesAndNewlines)
            return body.isEmpty ? nil : body
        }

        guard let titleLineIndex, titleLineIndex + 1 < textLines.count else {
            return nil
        }

        var bodyLines = Array(textLines[(titleLineIndex + 1)...])
        while bodyLines.first?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == true {
            bodyLines.removeFirst()
        }
        while bodyLines.last?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == true {
            bodyLines.removeLast()
        }

        let body = bodyLines.joined(separator: "\n")
        return body.isEmpty ? nil : body
    }

    private var textLines: [String] {
        // Splits CRLF once; components(separatedBy:) would add a blank line for each.
        text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).map(String.init)
    }

    private var titleLineIndex: Int? {
        textLines.firstIndex {
            !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    public static func normalizedTitle(_ title: String?) -> String? {
        guard let title else {
            return nil
        }

        let singleLine = title
            .components(separatedBy: .newlines)
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return singleLine.isEmpty ? nil : String(singleLine.prefix(120))
    }

    public static func normalizedGroup(_ group: String?) -> String? {
        normalizedTitle(group).map { String($0.prefix(40)).trimmingCharacters(in: .whitespaces) }
    }

    public static func normalizedTags(_ tags: [String]) -> [String] {
        Array(Set(tags.map {
            $0.trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased()
        }.filter { !$0.isEmpty }))
        .sorted()
    }
}
