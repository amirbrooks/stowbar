import AppKit
import StowbarCore
import Testing
@testable import StowbarApp

@MainActor
struct ShelfModelTests {
    private let store = ShelfStore()
    private let pasteboard = NSPasteboard(name: NSPasteboard.Name("stowbar-tests-\(UUID().uuidString)"))
    private let model: ShelfModel

    init() {
        let client = PasteboardClient(pasteboard: pasteboard)
        model = ShelfModel(
            store: store,
            copier: StashCopier(store: store, pasteboard: client),
            stasher: ClipboardStasher(store: store, pasteboard: client)
        )
    }

    private var clipboard: String? { pasteboard.string(forType: .string) }

    private func add(_ text: String, group: String? = nil) throws -> StashItem {
        store.ingest(text: text, group: group)
        return try #require(store.items.first { $0.text == text })
    }

    @Test
    func copiesPickedItemsTogetherInTheOrderTheyWerePicked() throws {
        let one = try add("**One**")
        let two = try add("Two {{blank}}")
        let gone = try add("Gone")
        for item in [two, gone, one] { model.toggleSelection(item) }
        store.delete(gone.id)

        model.copySelection()

        #expect(clipboard == "Two {{blank}}\n\n**One**")
        #expect(model.selectedItems.isEmpty)
        #expect(model.notice?.message == "2 copied as one.")
        #expect(store.item(withID: one.id)?.useCount == 1)
    }

    @Test
    func savesTypedTextToTheChosenGroupAndShowsIt() throws {
        model.query.searchText = "nothing"
        model.composerText = "Check this"
        model.chooseDestination("Research")
        #expect(model.destinationNames.contains("Research"))

        model.saveComposerText()

        #expect(store.items.first?.groupName == "Research")
        #expect(model.composerText.isEmpty)
        #expect(model.sections.flatMap(\.items).map(\.text) == ["Check this"])

        model.composerText = "Check this"
        model.saveComposerText()
        #expect(model.notice?.message == "Already in Research. Moved to the top.")

        model.composerText = " \n"
        model.saveComposerText()
        #expect(store.items.count == 1)
    }

    @Test
    func stashingAgainWithoutChoosingAGroupLeavesTheItemWhereItIs() throws {
        let item = try add("Filed", group: "Research")
        pasteboard.clearContents()
        pasteboard.setString("Filed", forType: .string)

        model.stashClipboard()
        #expect(store.item(withID: item.id)?.groupName == "Research")

        model.query.scope = .group(StashItem.promptsGroup)
        model.stashClipboard()
        #expect(store.item(withID: item.id)?.kind == .prompt)
        #expect(model.query.scope == .group(StashItem.promptsGroup))
    }

    @Test
    func reusesAGroupThatDiffersOnlyByCase() throws {
        _ = try add("A", group: "Research")
        let item = try add("B")

        model.move(item, to: " research ")
        #expect(store.item(withID: item.id)?.groupName == "Research")

        model.move(item, to: "  ")
        #expect(store.item(withID: item.id)?.groupName == "Research")
    }

    @Test
    func deleteCanBeUndone() throws {
        let item = try add("Keep me", group: "Research")
        model.toggleSelection(item)

        model.delete(item)
        #expect(store.items.isEmpty)
        model.undoDelete()

        #expect(store.items == [item])
        #expect(!model.isSelected(item))
        #expect(model.notice?.deleted.isEmpty == true)
    }

    @Test
    func undoRestoresEveryItemDeletedInARow() throws {
        let one = try add("One")
        let two = try add("Two")
        model.delete(one)
        model.delete(two)
        #expect(model.notice?.message == "2 deleted.")

        model.undoDelete()
        #expect(Set(store.items.map(\.id)) == [one.id, two.id])
    }

    @Test
    func undoRestoresTheRestWhenOneIsAlreadyBack() throws {
        let one = try add("One")
        let two = try add("Two")
        model.delete(one)
        model.delete(two)
        _ = try add("One")

        model.undoDelete()
        #expect(store.items.map(\.text).sorted() == ["One", "Two"])
    }

    @Test
    func untouchedEditorNeverOverwritesNewerText() throws {
        let one = try add("One")
        let two = try add("Two")
        model.beginEditing(one)
        try store.updateDetails(one.id, text: "Newer", title: "", tags: ["t"])

        model.beginEditing(two)
        #expect(model.editing?.itemID == two.id)
        #expect(store.item(withID: one.id)?.text == "Newer")
        #expect(store.item(withID: one.id)?.tags == ["t"])
    }

    @Test
    func editThatClashesWithAnotherChangeAsksBeforeReplacingIt() throws {
        let one = try add("One")
        model.beginEditing(one)
        model.editing?.draft.text = "Mine"
        try store.updateDetails(one.id, text: "Newer", title: "", tags: ["t"])

        let two = try add("Two")
        for _ in 0..<2 {
            model.beginEditing(two)
            #expect(store.item(withID: one.id)?.text == "Newer")
            #expect(model.editing?.errorMessage != nil)
        }

        model.saveEditing()
        #expect(store.item(withID: one.id)?.text == "Mine")
        #expect(store.item(withID: one.id)?.tags == ["t"])
    }

    @Test
    func escapeShowsAHiddenEditAndKeepsAWaitingUndo() throws {
        let one = try add("One")
        let two = try add("Two")
        model.beginEditing(one)
        model.editing?.draft.text = "Changed"
        model.delete(two)
        model.query.scope = .group("Research")

        #expect(model.cancel())
        #expect(model.query.scope == .all)
        #expect(model.notice?.deleted == [two])
    }

    @Test
    func browsingAGroupOnlySavesThereWhileItIsShowing() {
        model.query.scope = .group("Research")
        #expect(model.destination == "Research")
        model.query.scope = .all
        #expect(model.destination == StashItem.unsortedGroup)

        model.chooseDestination(StashItem.promptsGroup)
        model.query.scope = .group("Research")
        model.query.scope = .pinned
        #expect(model.destination == StashItem.promptsGroup)
    }

    @Test
    func editingAnotherCardSavesTheFirstOrKeepsItOpen() throws {
        let one = try add("One")
        let two = try add("Two")
        model.beginEditing(one)
        model.editing?.draft.text = "Two"
        model.beginEditing(two)
        #expect(model.editing?.itemID == one.id)
        #expect(model.editing?.draft.text == "Two")

        model.editing = nil
        model.beginEditing(one)
        model.editing?.draft.text = "Changed"
        model.beginEditing(two)
        #expect(model.editing?.itemID == two.id)
        #expect(store.item(withID: one.id)?.text == "Changed")
    }

    @Test
    func escapeStepsBackWithoutLosingAnEdit() throws {
        let item = try add("One")
        model.beginEditing(item)
        model.toggleSelection(item)
        model.query.searchText = "zzz"
        model.editing?.draft.text = "Changed"

        #expect(model.cancel())
        #expect(model.query.searchText.isEmpty)
        #expect(model.cancel())
        #expect(model.selectedItems.isEmpty)
        #expect(model.cancel())
        #expect(model.editing?.draft.text == "Changed")

        model.editing?.draft.text = "One"
        #expect(model.cancel())
        #expect(model.editing == nil)
        #expect(!model.cancel())
    }

    @Test
    func deleteUnsortedLeavesGroupsAlone() throws {
        _ = try add("Loose")
        _ = try add("Filed", group: "Research")
        #expect(model.cleanupCount == 1)

        model.deleteUnsorted()
        #expect(store.items.map(\.text) == ["Filed"])
    }

    @Test
    func arrowsAndReturnCopyWhatIsHighlighted() throws {
        _ = try add("Second")
        _ = try add("First")
        let order = model.sections.flatMap(\.items).map(\.text)

        model.copyHighlighted()
        #expect(clipboard == nil, "Return in an empty search must not replace the clipboard.")

        model.moveHighlight(by: 1)
        model.moveHighlight(by: 1)
        model.moveHighlight(by: 1)
        model.copyHighlighted()
        #expect(clipboard == order.last)

        model.query.searchText = "First"
        #expect(model.highlightedID == nil)
        model.copyHighlighted()
        #expect(clipboard == "First")
    }

    @Test
    func failedEditStaysOpenAndSavedEditKeepsTags() throws {
        _ = try add("Taken")
        let service = try add("Mine")
        try store.updateDetails(service.id, text: "Mine", title: "", tags: ["kept"])
        model.beginEditing(try #require(store.item(withID: service.id)))

        model.editing?.draft.text = "Taken"
        model.saveEditing()
        #expect(model.editing?.errorMessage != nil)

        model.editing?.draft.text = "Changed"
        model.saveEditing()
        #expect(model.editing == nil)
        #expect(store.item(withID: service.id)?.text == "Changed")
        #expect(store.item(withID: service.id)?.tags == ["kept"])
    }
}

struct StashPreviewTests {
    private func preview(_ text: String, title: String? = nil) -> String {
        String(StashPreview.text(for: StashItem(text: text, title: title)).characters)
    }

    @Test
    func hidesMarkdownSymbolsAndBlankLines() {
        #expect(preview("## Plan\n\nShip in **two *big* steps**:\n\n- Use `make`\n  * [Docs](https://a.b)") == "Plan\nShip in two big steps:\n• Use make\n  • Docs")
        #expect(preview("```swift\nlet a = b * c * d\n    **x**\n```") == "let a = b * c * d\n    **x**")
        #expect(preview("```npm install```\nthen *go*") == "npm install\nthen go")
        #expect(preview("See [docs](https://a.b/y_(z)).") == "See docs.")
        for text in ["```", "```js", "```\n```"] {
            #expect(!preview(text).isEmpty)
        }
        #expect(preview("Dear {{ client }}") == "Dear \u{2009}client\u{2009}")
    }

    @Test
    func leavesTextThatOnlyLooksLikeMarkdown() {
        for text in ["2 * 3 * 4", "**/*.ts and **/*.js", "def __init__(self):", "a*b*c", "f(*args, **kwargs)", "#hashtag", "x ** y ** z", "list[0](x y)", "handlers[i](event)"] {
            #expect(preview(text) == text)
        }
    }

    @Test
    func leadsWithTheTitleOnce() {
        #expect(preview("Body", title: "Name") == "Name. Body")
        #expect(preview("Body", title: "Ready?") == "Ready? Body")
        #expect(preview("Name and more", title: "Name") == "Name and more")
        #expect(preview("```\n```", title: "Name") == "Name")
    }

    @Test
    func staysQuickOnVeryLongText() {
        let start = ContinuousClock.now
        _ = preview(String(repeating: "**a *b `c [d](", count: 100_000))
        #expect(ContinuousClock.now - start < .seconds(1))
    }
}
