import AppKit
import Testing
@testable import StowbarApp

@MainActor
struct PasteboardClientTests {
    @Test
    func readsFormattingAsMarkdownUnlessPlainTextIsAskedFor() {
        withPasteboard { pasteboard, client in
            pasteboard.setString("<p>Use <b>two</b> steps</p>", forType: .html)
            #expect(client.read() == .text("Use **two** steps"))

            pasteboard.setString("Use two steps", forType: .string)
            #expect(client.read() == .text("Use **two** steps"))
            #expect(client.read(asPlainText: true) == .text("Use two steps"))
        }
    }

    @Test
    func refusesPrivateAndEmptyClipboards() {
        withPasteboard { pasteboard, client in
            #expect(client.read() == .empty)

            pasteboard.setString(" \n", forType: .string)
            #expect(client.read() == .empty)

            pasteboard.setString("example", forType: .string)
            pasteboard.setString("", forType: NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType"))
            #expect(client.read() == .confidential)
        }
    }

    @Test
    func writesTextExactly() {
        withPasteboard { _, client in
            let text = "    if a {\r\n\tb \"quoted\" --flag\r\n    }"
            #expect(client.writeString(text))
            #expect(client.read() == .text(text))
        }
    }

    private func withPasteboard(_ body: (NSPasteboard, PasteboardClient) -> Void) {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        pasteboard.clearContents()
        body(pasteboard, PasteboardClient(pasteboard: pasteboard))
    }
}
