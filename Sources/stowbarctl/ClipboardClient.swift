import AppKit
import Foundation

struct ClipboardClient {
    func writeString(_ text: String) throws {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        let success = pasteboard.setString(text, forType: .string)
        guard success else {
            throw CLIError.runtime("Unable to write text to the clipboard.")
        }
    }
}
