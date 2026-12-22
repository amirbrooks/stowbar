import Foundation
import StowbarCore

extension Runner {
    func runArchive(_ arguments: [String]) throws {
        guard let subcommand = arguments.first else {
            throw CLIError.usage("archive requires list, get, restore, delete, or clear.")
        }

        switch subcommand {
        case "list":
            try runArchiveList(Array(arguments.dropFirst()))
        case "get":
            try runArchiveGet(Array(arguments.dropFirst()))
        case "restore":
            try runArchiveRestore(Array(arguments.dropFirst()))
        case "delete":
            try runArchiveDelete(Array(arguments.dropFirst()))
        case "clear":
            try runArchiveClear(Array(arguments.dropFirst()))
        default:
            throw CLIError.usage("Unknown archive command '\(subcommand)'.")
        }
    }

    func runArchiveList(_ arguments: [String]) throws {
        let options = CLIArguments(arguments)
        let json = options.contains("--json")
        let filtered = options.removing(["--json", "--all"])
        let limit: Int?
        if options.contains("--all") {
            limit = nil
        } else if let value = optionValue("--limit", in: filtered) {
            guard let parsedLimit = Int(value), parsedLimit >= 1, parsedLimit <= 1000 else {
                throw CLIError.usage("--limit must be between 1 and 1000.")
            }
            limit = parsedLimit
        } else {
            limit = 100
        }

        let items = try service.listArchived(limit: limit)

        if json {
            try emitJSON(ArchivedItemListResponse(items: items))
        } else {
            for item in items {
                let pinMark = item.isPinned ? "[pin] " : ""
                CLIOutput.write("\(item.id.uuidString) \(pinMark)\(item.text)")
            }
        }
    }

    func runArchiveGet(_ arguments: [String]) throws {
        let options = CLIArguments(arguments)
        let json = options.contains("--json")
        let itemID = try parseItemID(from: options.removing(["--json"]))
        guard let item = try service.getArchived(itemID) else {
            throw CLIError.notFound("No archived stash item found for \(itemID.uuidString).")
        }

        if json {
            try emitJSON(ArchivedItemResponse(item: item))
        } else {
            CLIOutput.write(item.text)
        }
    }

    func runArchiveRestore(_ arguments: [String]) throws {
        let options = CLIArguments(arguments)
        let json = options.contains("--json")
        let itemID = try parseItemID(from: options.removing(["--json"]))
        guard let item = try service.restoreArchived(itemID: itemID) else {
            throw CLIError.notFound("No archived stash item found for \(itemID.uuidString).")
        }

        if json {
            try emitJSON(ItemResponse(item: item))
        } else {
            CLIOutput.write("Restored \(item.id.uuidString).")
        }
    }

    func runArchiveDelete(_ arguments: [String]) throws {
        let options = CLIArguments(arguments)
        let itemID = try parseItemID(from: options.removing(["--json"]))
        guard try service.deleteArchived(itemID: itemID) else {
            throw CLIError.notFound("No archived stash item found for \(itemID.uuidString).")
        }

        if options.contains("--json") {
            try emitJSON(DeleteResponse(deleted: true, itemID: itemID))
        } else {
            CLIOutput.write("Deleted \(itemID.uuidString).")
        }
    }

    func runArchiveClear(_ arguments: [String]) throws {
        let options = CLIArguments(arguments)
        guard options.removing(["--json"]).isEmpty else {
            throw CLIError.usage("archive clear takes no item. Use archive delete <id> for one.")
        }
        let removedCount = try service.clearArchive()

        if options.contains("--json") {
            try emitJSON(ClearResponse(removedCount: removedCount))
        } else {
            CLIOutput.write("Deleted \(removedCount) archived item\(removedCount == 1 ? "" : "s").")
        }
    }

    func runConfig(_ arguments: [String]) throws {
        guard let subcommand = arguments.first else {
            throw CLIError.usage("config requires get or set.")
        }

        switch subcommand {
        case "get":
            try runConfigGet(Array(arguments.dropFirst()))
        case "set":
            try runConfigSet(Array(arguments.dropFirst()))
        default:
            throw CLIError.usage("Unknown config command '\(subcommand)'.")
        }
    }

    func runConfigGet(_ arguments: [String]) throws {
        let options = CLIArguments(arguments)
        let json = options.contains("--json")

        if json {
            try emitJSON(ConfigurationResponse(configuration: service.configuration))
        } else {
            writeConfiguration(service.configuration)
        }
    }

    func runConfigSet(_ arguments: [String]) throws {
        let options = CLIArguments(arguments)
        let json = options.contains("--json")
        let filtered = options.removing(["--json"])

        var configuration = service.configuration
        if let value = optionValue("--max-unpinned-items", in: filtered) {
            guard let maxItems = Int(value), maxItems >= 8, maxItems <= 1000 else {
                throw CLIError.usage("--max-unpinned-items must be between 8 and 1000.")
            }
            configuration.maxItems = maxItems
        }

        if let value = optionValue("--retention", in: filtered) {
            configuration.expirationInterval = try expirationInterval(for: value)
        }

        try JSONStashConfigurationPersistence.live().save(configuration)
        service.configuration = configuration
        DistributedStashChangeNotifier().postMutation()
        _ = try service.enforceRetention()

        if json {
            try emitJSON(ConfigurationResponse(configuration: configuration))
        } else {
            writeConfiguration(configuration)
        }
    }

    private func optionValue(_ name: String, in arguments: [String]) -> String? {
        guard let index = arguments.firstIndex(of: name),
              arguments.indices.contains(index + 1)
        else {
            return nil
        }

        return arguments[index + 1]
    }

    private func expirationInterval(for value: String) throws -> TimeInterval? {
        switch value {
        case "until-deleted":
            return nil
        case "one-day":
            return 60 * 60 * 24
        case "seven-days":
            return 60 * 60 * 24 * 7
        default:
            throw CLIError.usage("--retention must be until-deleted, one-day, or seven-days.")
        }
    }

    private func writeConfiguration(_ configuration: StashConfiguration) {
        CLIOutput.write("max_unpinned_items=\(configuration.maxItems)")
        if let expirationInterval = configuration.expirationInterval {
            CLIOutput.write("expiration_interval=\(Int(expirationInterval))")
        } else {
            CLIOutput.write("expiration_interval=none")
        }
        CLIOutput.write("trim_whitespace=\(configuration.trimWhitespace)")
    }
}
