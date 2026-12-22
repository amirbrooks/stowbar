import Foundation

enum CLIOutput {
    private static let isTerminal = isatty(FileHandle.standardOutput.fileDescriptor) == 1

    static func write(_ text: String) {
        FileHandle.standardOutput.write(Data(((isTerminal ? showingHiddenCharacters(in: text) : text) + "\n").utf8))
    }

    static func write(_ json: Data) {
        let text = isTerminal ? Data(showingHiddenCharacters(in: String(decoding: json, as: UTF8.self), asJSON: true).utf8) : json
        FileHandle.standardOutput.write(text)
        FileHandle.standardOutput.write(Data("\n".utf8))
    }

    /// Saved text can hold characters that recolour, rewrite or reorder what a terminal shows. Pipes and files get it as saved.
    static func showingHiddenCharacters(in text: String, asJSON: Bool = false) -> String {
        text.replacingOccurrences(of: "\r\n", with: "\n", options: .literal).unicodeScalars.reduce(into: "") { result, scalar in
            let isControl = scalar.properties.generalCategory == .control && scalar != "\n" && scalar != "\t"
            let reordersText = (0x202A...0x202E).contains(scalar.value) || (0x2066...0x2069).contains(scalar.value)
            if isControl || reordersText {
                result += asJSON ? String(format: "\\u%04x", scalar.value) : "\\u{\(String(scalar.value, radix: 16))}"
            } else {
                result.unicodeScalars.append(scalar)
            }
        }
    }

    static func write(_ text: String, to stream: FileHandle) {
        stream.write(Data((text + "\n").utf8))
    }
}
