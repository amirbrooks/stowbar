import Foundation

public enum StashMutationError: LocalizedError, Equatable, Sendable {
    case emptyText
    case duplicateText(existingID: StashItem.ID)
    case itemNotFound

    public var errorDescription: String? {
        switch self {
        case .emptyText:
            return "Add some text before saving this stash."
        case .duplicateText:
            return "That text is already saved in another stash."
        case .itemNotFound:
            return "This stash was deleted, so your changes couldn’t be saved. Copy the text if you want to keep it."
        }
    }
}
