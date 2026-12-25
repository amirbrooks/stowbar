import Foundation
import StowbarCore

struct Runner {
    let arguments: [String]
    let service: StashCommandService
    let clipboard: ClipboardClient

    init(arguments: [String]) throws {
        self.init(arguments: arguments, service: try StashCommandService.live())
    }

    init(arguments: [String], service: StashCommandService) {
        self.arguments = arguments
        self.service = service
        self.clipboard = ClipboardClient()
    }

    func run() throws {
        guard let command = arguments.first else {
            throw CLIError.usage(helpText)
        }

        switch command {
        case "help", "--help", "-h":
            CLIOutput.write(helpText)
        case "list":
            try runList(Array(arguments.dropFirst()))
        case "put":
            try runPut(Array(arguments.dropFirst()))
        case "get":
            try runGet(Array(arguments.dropFirst()))
        case "edit":
            try runEdit(Array(arguments.dropFirst()))
        case "delete":
            try runDelete(Array(arguments.dropFirst()))
        case "pin":
            try runPin(Array(arguments.dropFirst()), pinned: true)
        case "unpin":
            try runPin(Array(arguments.dropFirst()), pinned: false)
        case "clear":
            try runClear(Array(arguments.dropFirst()))
        case "copy":
            try runCopy(Array(arguments.dropFirst()))
        case "metadata":
            try runMetadata(Array(arguments.dropFirst()))
        case "health":
            try runHealth(Array(arguments.dropFirst()))
        case "archive":
            try runArchive(Array(arguments.dropFirst()))
        case "config":
            try runConfig(Array(arguments.dropFirst()))
        default:
            throw CLIError.usage("Unknown command '\(command)'.\n\n\(helpText)")
        }
    }

    func parseItemID(from arguments: [String]) throws -> UUID {
        guard arguments.count == 1, let itemID = UUID(uuidString: arguments[0]) else {
            throw CLIError.usage("A single valid item UUID is required.")
        }

        return itemID
    }

    func emitJSON<T: Encodable>(_ value: T) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(value)
        CLIOutput.write(data)
    }

    var helpText: String {
        """
        stowbarctl

        Usage:
          stowbarctl list [--filter all|pinned|prompts|examples|notes] [--json]
          stowbarctl put [--pin] [--kind clip|prompt|example|note] [--title <title>] [--tags <a,b>] [--json] <text...>
          stowbarctl put --stdin [--pin] [--kind clip|prompt|example|note] [--title <title>] [--tags <a,b>] [--json]
          stowbarctl get <id> [--json]
          stowbarctl edit <id> [--stdin] [--json] <text...>
          stowbarctl delete <id> [--json]
          stowbarctl pin <id> [--json]
          stowbarctl unpin <id> [--json]
          stowbarctl clear --unpinned [--json]
          stowbarctl copy <id> [--json]
          stowbarctl metadata <id> [--title <title>] [--kind clip|prompt|example|note] [--tags <a,b>] [--slot 1-9] [--floating true|false] [--json]
          stowbarctl health [--json]
          stowbarctl archive list [--limit <count>|--all] [--json]
          stowbarctl archive get <id> [--json]
          stowbarctl archive restore <id> [--json]
          stowbarctl archive delete <id> [--json]
          stowbarctl archive clear [--json]
          stowbarctl config get [--json]
          stowbarctl config set [--max-unpinned-items <count>] [--retention until-deleted|one-day|seven-days] [--json]
        """
    }
}
