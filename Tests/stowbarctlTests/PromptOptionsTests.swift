import StowbarCore
import Testing
@testable import stowbarctl

/// Runs commands against an in-memory shelf, never the user's own.
struct PromptOptionsTests {
    private let service = StashCommandService(repository: InMemoryStashRepository())

    @Test
    func putSavesAPromptWithItsDetailsAndPlainText() throws {
        try run("put", "--kind", "prompt", "--title", "Client update", "--tags", "Client,writing", "Write", "to", "{{client}}")

        let item = try #require(try service.list().first)
        #expect(item.text == "Write to {{client}}")
        #expect(item.kind == .prompt)
        #expect(item.title == "Client update")
        #expect(item.tags == ["client", "writing"])
    }

    @Test
    func metadataChangesOnlyWhatIsGivenAndClearsWithAnEmptyValue() throws {
        let item = try #require(try service.put(text: "Body", title: "Old", kind: .prompt, tags: ["a"]))

        try run("metadata", item.id.uuidString, "--title", "New")
        #expect(try service.get(item.id)?.title == "New")
        #expect(try service.get(item.id)?.tags == ["a"])

        try run("metadata", item.id.uuidString, "--title", "", "--tags", "")
        #expect(try service.get(item.id)?.title == nil)
        #expect(try service.get(item.id)?.tags == [])
        #expect(try service.get(item.id)?.kind == .prompt)
    }

    @Test(arguments: [
        ["put", "text", "--title"],
        ["put", "--title", "--pin", "text"],
        ["put", "--kind", "bogus", "text"],
    ])
    func badOptionsSaveNothing(arguments: [String]) throws {
        #expect(throws: CLIError.self) {
            try Runner(arguments: arguments, service: service).run()
        }
        #expect(try service.list().isEmpty)
    }

    private func run(_ arguments: String...) throws {
        try Runner(arguments: arguments, service: service).run()
    }
}
