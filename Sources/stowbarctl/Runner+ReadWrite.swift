import Foundation
import StowbarCore

extension Runner {
    func runGet(_ arguments: [String]) throws {
        let options = CLIArguments(arguments)
        let json = options.contains("--json")
        let filtered = options.removing(["--json"])
        let itemID = try parseItemID(from: filtered)
        guard let item = try service.get(itemID) else {
            throw CLIError.notFound("No stash item found for \(itemID.uuidString).")
        }

        if json {
            try emitJSON(ItemResponse(item: item))
        } else {
            CLIOutput.write(item.text)
        }
    }

    func runDelete(_ arguments: [String]) throws {
        let options = CLIArguments(arguments)
        let json = options.contains("--json")
        let filtered = options.removing(["--json"])
        let itemID = try parseItemID(from: filtered)
        let deleted = try service.delete(itemID: itemID)
        guard deleted else {
            throw CLIError.notFound("No stash item found for \(itemID.uuidString).")
        }

        if json {
            try emitJSON(DeleteResponse(deleted: true, itemID: itemID))
        } else {
            CLIOutput.write("Deleted \(itemID.uuidString).")
        }
    }

    func runEdit(_ arguments: [String]) throws {
        let options = CLIArguments(arguments)
        let json = options.contains("--json")
        let useStdin = options.contains("--stdin")
        let filtered = options.removing(["--json", "--stdin"])

        guard let rawItemID = filtered.first, let itemID = UUID(uuidString: rawItemID) else {
            throw CLIError.usage("edit requires a valid item UUID.")
        }

        let text = try readTextInput(
            commandName: "edit",
            arguments: Array(filtered.dropFirst()),
            useStdin: useStdin
        )

        let item: StashItem
        do {
            guard let updatedItem = try service.updateText(itemID: itemID, text: text) else {
                throw CLIError.notFound("No stash item found for \(itemID.uuidString).")
            }
            item = updatedItem
        } catch let error as StashMutationError {
            throw CLIError.runtime(error.localizedDescription)
        }

        if json {
            try emitJSON(ItemResponse(item: item))
        } else {
            CLIOutput.write(item.id.uuidString)
        }
    }

    func runPin(_ arguments: [String], pinned: Bool) throws {
        let options = CLIArguments(arguments)
        let json = options.contains("--json")
        let filtered = options.removing(["--json"])
        let itemID = try parseItemID(from: filtered)
        guard let item = try service.setPinned(pinned, itemID: itemID) else {
            throw CLIError.notFound("No stash item found for \(itemID.uuidString).")
        }

        if json {
            try emitJSON(ItemResponse(item: item))
        } else {
            CLIOutput.write("\(pinned ? "Pinned" : "Unpinned") \(item.id.uuidString).")
        }
    }

    func runClear(_ arguments: [String]) throws {
        let options = CLIArguments(arguments)
        let json = options.contains("--json")
        guard options.contains("--unpinned") else {
            throw CLIError.usage("clear currently requires --unpinned.")
        }

        let removedCount = try service.clearUnpinned()
        if json {
            try emitJSON(ClearResponse(removedCount: removedCount))
        } else {
            CLIOutput.write("Removed \(removedCount) unsorted item(s). Prompts, pinned items and anything in a group were kept.")
        }
    }

    func runCopy(_ arguments: [String]) throws {
        let options = CLIArguments(arguments)
        let json = options.contains("--json")
        let filtered = options.removing(["--json"])
        let itemID = try parseItemID(from: filtered)
        guard let text = try service.copyText(for: itemID) else {
            throw CLIError.notFound("No stash item found for \(itemID.uuidString).")
        }

        try clipboard.writeString(text)
        // The text is already copied, so a busy database must not report failure.
        _ = try? service.recordUse(itemID: itemID)

        if json {
            try emitJSON(CopyResponse(copied: true, itemID: itemID))
        } else {
            CLIOutput.write("Copied \(itemID.uuidString) to the clipboard.")
        }
    }

    func runMetadata(_ arguments: [String]) throws {
        let options = CLIArguments(arguments)
        let json = options.contains("--json")
        let metadataOptions = CLIArguments(options.removing(["--json"]))
        let filtered = metadataOptions.removingValueFlags(["--title", "--kind", "--tags", "--slot", "--floating"])
        let itemID = try parseItemID(from: filtered)
        let title = try options.requiredValue(after: "--title")
        let kind = try parseKind(options.value(after: "--kind"))
        let tags = try parseTags(options.requiredValue(after: "--tags"))
        let pinSlot = try parsePinSlot(options.value(after: "--slot"))
        let isFloating = try parseBool(options.value(after: "--floating"), flag: "--floating")

        guard title != nil || kind != nil || tags != nil || pinSlot != nil || isFloating != nil else {
            throw CLIError.usage("metadata requires --title, --kind, --tags, --slot, or --floating.")
        }

        guard let item = try service.updateMetadata(
            itemID: itemID,
            title: title,
            kind: kind,
            tags: tags,
            pinSlot: pinSlot,
            isFloating: isFloating
        ) else {
            throw CLIError.notFound("No stash item found for \(itemID.uuidString).")
        }

        if json {
            try emitJSON(ItemResponse(item: item))
        } else {
            CLIOutput.write("Updated \(item.id.uuidString).")
        }
    }

    func runHealth(_ arguments: [String]) throws {
        let options = CLIArguments(arguments)
        let json = options.contains("--json")
        let health = try service.health()

        if json {
            try emitJSON(health)
        } else {
            CLIOutput.write("items=\(health.itemCount)")
            CLIOutput.write("archived_items=\(health.archivedItemCount)")
            CLIOutput.write("storage=\(health.storageKind)")
            CLIOutput.write("max_unpinned_items=\(health.maxUnpinnedItems)")
            if let expirationInterval = health.expirationInterval {
                CLIOutput.write("expiration_interval=\(Int(expirationInterval))")
            } else {
                CLIOutput.write("expiration_interval=none")
            }
            if let storagePath = health.storagePath {
                CLIOutput.write("path=\(storagePath)")
            }
        }
    }

    func parseTags(_ value: String?) -> [String]? {
        value.map { StashItem.normalizedTags($0.components(separatedBy: ",")) }
    }

    func parseKind(_ value: String?) throws -> StashItemKind? {
        guard let value else {
            return nil
        }

        guard let kind = StashItemKind(rawValue: value) else {
            throw CLIError.usage("--kind must be one of: clip, prompt, example, note.")
        }

        return kind
    }

    private func parsePinSlot(_ value: String?) throws -> Int? {
        guard let value else {
            return nil
        }

        guard let slot = Int(value), (1...9).contains(slot) else {
            throw CLIError.usage("--slot must be a number from 1 to 9.")
        }

        return slot
    }

    private func parseBool(_ value: String?, flag: String) throws -> Bool? {
        guard let value else {
            return nil
        }

        switch value.lowercased() {
        case "true", "yes", "1":
            return true
        case "false", "no", "0":
            return false
        default:
            throw CLIError.usage("\(flag) must be true or false.")
        }
    }
}
