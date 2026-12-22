import Foundation
import Testing
@testable import StowbarApp
@testable import StowbarCore

struct ShelfListQueryTests {
    @Test
    func searchFindsTagsTheWayRowsShowThem() {
        let tagged = StashItem(text: "Body", tags: ["client"])
        let other = StashItem(text: "Other")

        #expect(ShelfListQuery(searchText: "#client").apply(to: [tagged, other]) == [tagged])
        #expect(ShelfListQuery(searchText: "client").apply(to: [tagged, other]) == [tagged])
    }

    @Test
    func queryFiltersSearchesAndSortsItems() {
        let now = Date(timeIntervalSince1970: 1_000)
        let pinned = makeItem(
            "Pinned support reply",
            id: makeID(1),
            isPinned: true,
            createdAt: now.addingTimeInterval(-300),
            updatedAt: now.addingTimeInterval(-100)
        )
        let newest = makeItem(
            "Release checklist",
            id: makeID(2),
            createdAt: now.addingTimeInterval(-200),
            updatedAt: now
        )
        let older = makeItem(
            "Demo prompt",
            id: makeID(3),
            createdAt: now.addingTimeInterval(-100),
            updatedAt: now.addingTimeInterval(-200)
        )

        let pinnedResults = ShelfListQuery(
            searchText: "support",
            scope: .pinned,
            sort: .updated
        )
        .apply(to: [older, newest, pinned])

        #expect(pinnedResults.map(\.id) == [pinned.id])

        let titleResults = ShelfListQuery(
            searchText: "",
            scope: .all,
            sort: .title
        )
        .apply(to: [newest, pinned, older])

        #expect(titleResults.map(\.displayTitle) == ["Demo prompt", "Pinned support reply", "Release checklist"])
    }

    @Test
    func sectionsShowPinnedOnceThenPromptsThenGroupsThenUnsorted() {
        let now = Date(timeIntervalSince1970: 2_000)
        func item(_ text: String, _ kind: StashItemKind = .clip, group: String? = nil, tags: [String] = [], pinned: Bool = false) -> StashItem {
            StashItem(text: text, isPinned: pinned, kind: kind, group: group, tags: tags, createdAt: now, updatedAt: now)
        }
        let items = [
            item("clip"), item("pinned", .prompt, pinned: true), item("prompt", .prompt, tags: ["code"]),
            item("tagged", tags: ["writing"]), item("filed", .prompt, group: "Research"), item("note", .note),
        ]

        let sections = ShelfListQuery().sections(of: items)

        #expect(sections.map(\.title) == ["Pinned", "Prompts", "Notes", "Research", "Writing", "Unsorted"])
        #expect(sections.flatMap(\.items).map(\.text) == ["pinned", "prompt", "note", "filed", "tagged", "clip"])
        #expect(ShelfListQuery(scope: .group("Prompts")).sections(of: items).flatMap(\.items).count == 2)
        #expect(ShelfListQuery(searchText: "zzz").sections(of: items).isEmpty)
    }
}

private func makeItem(
    _ text: String,
    id: UUID,
    isPinned: Bool = false,
    kind: StashItemKind = .clip,
    createdAt: Date,
    updatedAt: Date
) -> StashItem {
    StashItem(
        id: id,
        text: text,
        isPinned: isPinned,
        kind: kind,
        createdAt: createdAt,
        updatedAt: updatedAt
    )
}

private func makeID(_ value: UInt8) -> UUID {
    UUID(uuid: (
        0, 0, 0, 0,
        0, 0,
        0, 0,
        0, 0,
        0, 0, 0, 0, 0, value
    ))
}
