import Foundation

struct ShortcutStore {
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func loadBinding(for definition: ShortcutDefinition) -> ShortcutBinding? {
        let binding = definition.loadBinding(from: defaults)

        guard let binding else {
            return nil
        }

        guard ShortcutBinding.isSafeGlobalHotKey(binding.carbonModifiers) else {
            definition.persist(definition.defaultBinding, in: defaults)
            return definition.defaultBinding
        }

        return binding
    }

    func persist(_ binding: ShortcutBinding?, for definition: ShortcutDefinition) {
        definition.persist(binding, in: defaults)
    }
}
