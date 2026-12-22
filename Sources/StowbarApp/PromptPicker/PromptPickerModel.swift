import Foundation
import Observation
import StowbarCore

@MainActor
@Observable
final class PromptPickerModel {
    enum Scope: String, CaseIterable, Identifiable {
        case prompts
        case everything

        var id: String { rawValue }

        var title: String {
            switch self {
            case .prompts:
                return "Prompts"
            case .everything:
                return "All Items"
            }
        }
    }

    var searchText = "" {
        didSet { selectedID = nil }
    }

    var scope: Scope = .prompts {
        didSet { selectedID = nil }
    }

    private var selectedID: StashItem.ID?

    @ObservationIgnored
    private let store: ShelfStore
    @ObservationIgnored
    private let onCopy: (StashItem) -> Void
    @ObservationIgnored
    private let onClose: () -> Void

    init(
        store: ShelfStore,
        onCopy: @escaping (StashItem) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.store = store
        self.onCopy = onCopy
        self.onClose = onClose
    }

    var results: [StashItem] {
        let items = scope == .prompts ? store.items.filter(\.isPrompt) : store.items
        return StashSearch.rank(items, query: searchText)
    }

    /// The first result is selected until the user moves, so Return always copies the best match.
    var selectedItem: StashItem? {
        let results = results
        return results.first { $0.id == selectedID } ?? results.first
    }

    var hasPrompts: Bool {
        store.items.contains(where: \.isPrompt)
    }

    func select(_ item: StashItem) {
        selectedID = item.id
    }

    func pick(_ item: StashItem) {
        onCopy(item)
    }

    func perform(_ command: PromptPickerCommand) {
        switch command {
        case .moveUp:
            moveSelection(by: -1)
        case .moveDown:
            moveSelection(by: 1)
        case .confirm:
            if let selectedItem {
                pick(selectedItem)
            }
        case .toggleScope:
            scope = scope == .prompts ? .everything : .prompts
        case .slot(let slot):
            if let item = store.items.first(where: { $0.pinSlot == slot }) {
                pick(item)
            }
        case .cancel:
            onClose()
        }
    }

    private func moveSelection(by offset: Int) {
        let results = results
        guard let selectedItem, let index = results.firstIndex(of: selectedItem) else {
            return
        }

        selectedID = results[min(max(index + offset, 0), results.count - 1)].id
    }
}
