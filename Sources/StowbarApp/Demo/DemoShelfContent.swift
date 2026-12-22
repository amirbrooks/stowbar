import Foundation
import StowbarCore

enum DemoShelfContent {
    @MainActor
    static func makeStore(referenceDate: Date = .now) -> ShelfStore {
        let configuration = StashConfiguration(
            maxItems: 12,
            trimWhitespace: true,
            expirationInterval: nil
        )
        let items = sampleItems(referenceDate: referenceDate)
        let service = StashCommandService(
            configuration: configuration,
            repository: InMemoryStashRepository(items: items)
        )

        return ShelfStore(
            items: items,
            configuration: configuration,
            service: service
        )
    }

    private static func sampleItems(referenceDate: Date) -> [StashItem] {
        let samples: [StashItem] = [
            StashItem(
                text: "Review this change for bugs a user would notice. List each one with the file, the steps to reproduce it, and the smallest fix.",
                title: "Find real bugs",
                isPinned: true,
                kind: .prompt,
                tags: ["code"],
                pinSlot: 1
            ),
            StashItem(
                text: "Write a short project update for {{client}}. Cover what changed this week, what is next, and *one* question they need to answer.",
                title: "Client update",
                kind: .prompt,
                tags: ["client", "writing"]
            ),
            StashItem(
                text: "Summarise these notes into decisions, owners and open questions.",
                title: "Notes to actions",
                kind: .prompt,
                tags: ["writing"]
            ),
            StashItem(
                text: "**Negation in inherited configs.** The moment a config can extend a base or preset, someone needs to *remove* an extension the base added.",
                group: "Research"
            ),
            StashItem(
                text: "Use **TOML as the default declarative format**, backed by a published schema",
                group: "Configuration"
            ),
            StashItem(
                text: "Keep the core configuration declarative even if you later add an optional TypeScript escape hatch",
                group: "Configuration"
            ),
            StashItem(
                text: """
                Release checklist

                - Notarised build
                - Public Sparkle feed
                - Clean install verified
                """
            ),
        ]
        return samples.enumerated().map { index, sample in
            var item = sample
            item.updatedAt = referenceDate.addingTimeInterval(Double(index + 1) * -240)
            return item
        }
    }
}
