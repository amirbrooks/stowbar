import Foundation
import StowbarCore

extension Runner {
    func runPut(_ arguments: [String]) throws {
        let options = CLIArguments(arguments)
        let json = options.contains("--json")
        let pin = options.contains("--pin")
        let useStdin = options.contains("--stdin")
        let kind = try parseKind(options.requiredValue(after: "--kind"))
        let title = try options.requiredValue(after: "--title")
        let tags = try parseTags(options.requiredValue(after: "--tags"))
        let filtered = CLIArguments(options.removingValueFlags(["--kind", "--title", "--tags"]))
            .removing(["--json", "--pin", "--stdin"])

        let text = try readTextInput(commandName: "put", arguments: filtered, useStdin: useStdin)

        guard let item = try service.put(text: text, pin: pin, title: title, kind: kind, tags: tags) else {
            throw CLIError.runtime("No text was stashed.")
        }

        if json {
            try emitJSON(ItemResponse(item: item))
        } else {
            CLIOutput.write(item.id.uuidString)
        }
    }
}
