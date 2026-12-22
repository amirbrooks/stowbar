import Foundation
import Observation

@MainActor
@Observable
final class ShortcutManager {
    typealias Handler = @MainActor @Sendable () -> Void
    private let definitions = ShortcutCatalog.allDefinitions

    private(set) var runtimes: [ShortcutAction: ShortcutRuntimeState]

    @ObservationIgnored
    private let store: ShortcutStore
    @ObservationIgnored
    private var controllers: [ShortcutAction: GlobalHotKeyController] = [:]
    @ObservationIgnored
    private var suppressedActions: Set<ShortcutAction> = []

    init(store: ShortcutStore = ShortcutStore()) {
        self.store = store
        self.runtimes = Dictionary(
            uniqueKeysWithValues: definitions.map { definition in
                (
                    definition.action,
                    ShortcutRuntimeState(binding: store.loadBinding(for: definition), warning: nil)
                )
            }
        )
    }

    func connectHotKeys(_ handlers: [ShortcutAction: Handler]) {
        controllers = Dictionary(
            uniqueKeysWithValues: definitions.compactMap { definition in
                guard let handler = handlers[definition.action] else {
                    return nil
                }

                return (
                    definition.action,
                    GlobalHotKeyController(hotKeyID: definition.hotKeyID, action: handler)
                )
            }
        )

        refreshRegistrations()
    }

    func binding(for action: ShortcutAction) -> ShortcutBinding? {
        runtimes[action]?.binding
    }

    func updateBinding(_ binding: ShortcutBinding?, for action: ShortcutAction) {
        guard runtimes[action]?.binding != binding else {
            return
        }

        runtimes[action]?.binding = binding
        refreshRegistrations()
    }

    func warning(for action: ShortcutAction) -> String? {
        runtimes[action]?.warning
    }

    func displayLabel(for action: ShortcutAction) -> String {
        binding(for: action)?.displayLabel ?? "Disabled"
    }

    func menuShortcut(for action: ShortcutAction) -> ShortcutBinding? {
        guard !suppressedActions.contains(action), let binding = binding(for: action) else {
            return nil
        }

        return binding.keyEquivalent == nil ? nil : binding
    }

    var warningSummary: String? {
        ShortcutAction.allCases.compactMap { warning(for: $0) }.first
    }

    private func refreshRegistrations() {
        suppressedActions = []

        for definition in definitions {
            store.persist(runtimes[definition.action]?.binding, for: definition)
            runtimes[definition.action]?.warning = nil
        }

        var claimedKeys: [String: ShortcutAction] = [:]

        let definitionsByPriority = definitions.sorted {
            $0.conflictPriority > $1.conflictPriority
        }

        for definition in definitionsByPriority {
            let action = definition.action
            let binding = runtimes[action]?.binding

            guard let binding else {
                controllers[action]?.clear()
                continue
            }

            if let winner = claimedKeys[binding.registrationKey] {
                let winnerTitle = winner.definition.title
                runtimes[action]?.warning = "\(definition.title) is using the same key combo as \(winnerTitle). \(winnerTitle) keeps priority until you change one of them."
                suppressedActions.insert(action)
                controllers[action]?.clear()
                continue
            }

            claimedKeys[binding.registrationKey] = action

            if let controller = controllers[action], !controller.updateShortcut(binding) {
                runtimes[action]?.warning = "macOS declined this shortcut. It may already be reserved by the system or another app."
            }
        }
    }
}

struct ShortcutRuntimeState: Equatable {
    var binding: ShortcutBinding?
    var warning: String?
}
