import Foundation
import Testing
@testable import StowbarCore

struct StashSearchTests {
    private let now = Date(timeIntervalSince1970: 1_000_000)

    @Test
    func everyWordMustMatch() {
        let items = [item("Client update", tags: ["writing"]), item("Client invoice")]

        #expect(titles(items, "client writing") == ["Client update"])
        #expect(titles(items, "client missing").isEmpty)
    }

    @Test
    func titleMatchesRankAboveTextEvenWhenTheTextMatchIsUsedMore() {
        let items = [
            item("Weekly summary", text: "Review the week", useCount: 20, lastUsedAt: now),
            item("Code review"),
            item("Review notes"),
        ]

        #expect(titles(items, "review") == ["Review notes", "Code review", "Weekly summary"])
    }

    @Test
    func emptySearchPutsRecentlyUsedItemsFirst() {
        let items = [
            item("Never used"),
            item("Used long ago", useCount: 20, lastUsedAt: now.addingTimeInterval(-86_400 * 120)),
            item("Used today", useCount: 1, lastUsedAt: now),
        ]

        #expect(titles(items, "  ") == ["Used today", "Used long ago", "Never used"])
    }

    @Test
    func hashSearchesTagsOnlyAndInitialsFindTitles() {
        let items = [item("Client release notes"), item("Other", tags: ["client"])]

        #expect(titles(items, "#cli") == ["Other"])
        #expect(titles(items, "crn") == ["Client release notes"])
    }

    private func titles(_ items: [StashItem], _ query: String) -> [String] {
        StashSearch.rank(items, query: query, now: now).map(\.displayTitle)
    }

    private func item(
        _ title: String,
        text: String = "Body",
        tags: [String] = [],
        useCount: Int = 0,
        lastUsedAt: Date? = nil
    ) -> StashItem {
        StashItem(
            text: text,
            title: title,
            kind: .prompt,
            tags: tags,
            createdAt: now,
            updatedAt: now,
            useCount: useCount,
            lastUsedAt: lastUsedAt
        )
    }
}
