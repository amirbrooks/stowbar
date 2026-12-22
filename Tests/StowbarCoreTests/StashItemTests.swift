import Testing
@testable import StowbarCore

struct StashItemTests {
    @Test
    func singleLineTextUsesOnlyTheDisplayTitle() {
        let item = StashItem(text: "One compact clipboard value")

        #expect(item.displayTitle == "One compact clipboard value")
        #expect(item.displayBody == nil)
    }

    @Test
    func multilineTextDoesNotRepeatItsDisplayTitle() {
        let item = StashItem(
            text: """
            Release checklist
            - notarized build
            - public Sparkle feed
            """
        )

        #expect(item.displayTitle == "Release checklist")
        #expect(item.displayBody == "- notarized build\n- public Sparkle feed")
    }

    @Test
    func displayContentIgnoresLeadingBlankLines() {
        let item = StashItem(text: "\n  \nTitle\nBody")

        #expect(item.displayTitle == "Title")
        #expect(item.displayBody == "Body")
    }

    @Test
    func displayBodyPreservesMeaningfulIndentation() {
        let item = StashItem(text: "Example\n  nested value\n    deeper value\n")

        #expect(item.displayBody == "  nested value\n    deeper value")
    }
}
