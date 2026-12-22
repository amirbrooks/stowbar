import AppKit
import Carbon.HIToolbox
import StowbarCore
import Testing
@testable import StowbarApp

@MainActor
struct PromptPickerTests {
    @Test
    func returnCopiesTheSelectedPrompt() throws {
        let picker = try Picker()
        picker.model.searchText = "plain"

        picker.perform(.moveDown)
        picker.perform(.moveDown)
        picker.perform(.moveUp)
        picker.perform(.moveDown)
        let selected = try #require(picker.model.selectedItem)
        picker.perform(.confirm)

        #expect(selected.id == picker.model.results[1].id)
        #expect(picker.copied == [selected.text])
    }

    @Test
    func selectionStopsAtTheEndsAndResetsWhenTheSearchChanges() throws {
        let picker = try Picker()

        picker.perform(.moveUp)
        #expect(picker.model.selectedItem == picker.model.results.first)

        for _ in 0..<10 { picker.perform(.moveDown) }
        #expect(picker.model.selectedItem == picker.model.results.last)

        picker.model.searchText = "plain"
        #expect(picker.model.selectedItem == picker.model.results.first)
    }

    @Test
    func showsOnlyPromptsUntilTheScopeChanges() throws {
        let picker = try Picker()
        #expect(!picker.model.results.contains { $0.text == "A clip with {{field}}" })

        picker.perform(.toggleScope)
        picker.model.searchText = "clip"
        picker.perform(.confirm)

        #expect(picker.copied == ["A clip with {{field}}"])
    }

    @Test
    func promptsWithBlanksAreCopiedAsWritten() throws {
        let picker = try Picker()
        picker.model.searchText = "letter"
        picker.perform(.confirm)

        #expect(picker.copied == ["Dear {{name}}, {{tone}}"])
    }

    @Test
    func offersEverythingInThePromptsGroup() throws {
        let service = StashCommandService(repository: InMemoryStashRepository())
        try service.put(text: "Tagged", tags: ["prompts"])

        #expect(Picker(store: ShelfStore(service: service)).model.results.map(\.text) == ["Tagged"])
    }

    @Test
    func escapeCloses() throws {
        let picker = try Picker()
        picker.perform(.cancel)

        #expect(picker.closeCount == 1)
    }

    @Test
    func slotShortcutPicksThatItem() throws {
        let picker = try Picker()

        picker.perform(.slot(4))
        #expect(picker.copied.isEmpty)
        picker.perform(.slot(2))

        #expect(picker.copied == ["Plain two"])
    }

    @Test
    func keysMapToCommands() {
        func command(_ key: Int, _ characters: String = "", _ flags: NSEvent.ModifierFlags = []) -> PromptPickerCommand? {
            PromptPickerCommand(keyCode: UInt16(key), characters: characters, modifierFlags: flags)
        }

        // Real arrow events also carry the numeric-pad and function flags.
        #expect(command(kVK_DownArrow, "", [.numericPad, .function]) == .moveDown)
        #expect(command(kVK_Return) == .confirm)
        #expect(command(kVK_Return, "", .command) == .confirm)
        #expect(command(kVK_Return, "", .option) == nil)
        #expect(command(kVK_ANSI_E, "e", .command) == .toggleScope)
        #expect(command(kVK_ANSI_2, "2", .command) == .slot(2))
        #expect(command(kVK_ANSI_0, "0", .command) == nil)
        #expect(command(kVK_ANSI_E, "e") == nil)
    }

    @Test
    func newShortcutDoesNotClashWithTheDefaults() {
        let bindings = ShortcutAction.allCases.compactMap(\.definition.defaultBinding?.registrationKey)
        let hotKeyIDs = ShortcutAction.allCases.map(\.definition.hotKeyID)

        #expect(Set(bindings).count == ShortcutAction.allCases.count)
        #expect(Set(hotKeyIDs).count == ShortcutAction.allCases.count)
    }

}

@MainActor
private final class Picker {
    private(set) var model: PromptPickerModel!
    private(set) var copied: [String] = []
    private(set) var closeCount = 0

    convenience init() throws {
        self.init(store: try Self.makeStore())
    }

    init(store: ShelfStore) {
        model = PromptPickerModel(
            store: store,
            onCopy: { [unowned self] item in copied.append(item.text) },
            onClose: { [unowned self] in closeCount += 1 }
        )
    }

    func perform(_ command: PromptPickerCommand) {
        model.perform(command)
    }

    static func makeStore() throws -> ShelfStore {
        let service = StashCommandService(repository: InMemoryStashRepository())
        try service.put(text: "Plain one", kind: .prompt)
        let second = try service.put(text: "Plain two", kind: .prompt)
        try service.put(text: "Dear {{name}}, {{tone}}", title: "Letter", kind: .prompt)
        try service.put(text: "A clip with {{field}}")
        try service.updateMetadata(itemID: #require(second).id, pinSlot: 2)
        return ShelfStore(service: service)
    }
}
