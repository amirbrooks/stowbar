import Foundation
import StowbarCore

extension Runner {
    func runList(_ arguments: [String]) throws {
        let options = CLIArguments(arguments)
        let json = options.contains("--json")
        let filter = try parseListFilter(options.value(after: "--filter"))
        let items = try service.list().filter { item in
            switch filter {
            case .all:
                return true
            case .pinned:
                return item.isPinned
            case .prompts:
                return item.kind == .prompt
            case .examples:
                return item.kind == .example
            case .notes:
                return item.kind == .note
            }
        }

        if json {
            try emitJSON(ItemListResponse(items: items))
        } else {
            if items.isEmpty {
                CLIOutput.write("No stashed items.")
                return
            }

            for item in items {
                CLIOutput.write("\(item.id.uuidString) \(summaryPrefix(for: item))\(item.displayTitle)")
            }
        }
    }

    private func parseListFilter(_ value: String?) throws -> ListFilter {
        guard let value else {
            return .all
        }

        guard let filter = ListFilter(rawValue: value) else {
            throw CLIError.usage("--filter must be one of: all, pinned, prompts, examples, notes.")
        }

        return filter
    }

    private func summaryPrefix(for item: StashItem) -> String {
        var parts: [String] = []
        if item.kind != .clip {
            parts.append(item.kind.rawValue)
        }
        if let pinSlot = item.pinSlot {
            parts.append("slot \(pinSlot)")
        } else if item.isPinned {
            parts.append("pin")
        }

        guard !parts.isEmpty else {
            return ""
        }

        return "[\(parts.joined(separator: ", "))] "
    }
}

private enum ListFilter: String {
    case all
    case pinned
    case prompts
    case examples
    case notes
}
