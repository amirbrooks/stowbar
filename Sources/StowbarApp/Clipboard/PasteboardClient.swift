import AppKit
import StowbarCore

enum ClipboardText: Equatable {
    case text(String)
    /// Marked private by a password manager.
    case confidential
    case empty
}

@MainActor
final class PasteboardClient {
    /// Types apps add to say "do not keep this". See nspasteboard.org.
    private static let confidentialTypes: Set<String> = [
        "org.nspasteboard.ConcealedType",
        "org.nspasteboard.TransientType",
        "com.agilebits.onepassword"
    ]

    private let pasteboard: NSPasteboard

    init(pasteboard: NSPasteboard = .general) {
        self.pasteboard = pasteboard
    }

    /// Web formatting becomes Markdown unless `asPlainText` is set or the conversion might change the words.
    func read(asPlainText: Bool = false) -> ClipboardText {
        let types = (pasteboard.pasteboardItems ?? []).flatMap(\.types).map(\.rawValue)
        guard Self.confidentialTypes.isDisjoint(with: types) else {
            return .confidential
        }

        let plainText = pasteboard.string(forType: .string)
        if !asPlainText,
           let html = pasteboard.string(forType: .html),
           let markdown = MarkdownFromHTML.convert(html, plainText: plainText) {
            return .text(markdown)
        }

        guard let plainText, !plainText.allSatisfy(\.isWhitespace) else {
            return .empty
        }
        return .text(plainText)
    }

    func writeString(_ value: String) -> Bool {
        pasteboard.clearContents()
        return pasteboard.setString(value, forType: .string)
    }
}
