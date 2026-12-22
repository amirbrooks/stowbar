import SwiftUI

struct ShortcutSettingsSection: View {
    let shortcutManager: ShortcutManager
    let action: ShortcutAction
    let warning: String?

    var body: some View {
        Section(definition.title) {
            ShortcutRecorderField(binding: binding)

            Menu("Use Suggested Shortcut") {
                ForEach(definition.suggestions) { suggestion in
                    Button(suggestion.title) {
                        shortcutManager.updateBinding(suggestion.binding, for: action)
                    }
                }
            }

            Text(activeNote)
                .font(.callout)
                .foregroundStyle(.secondary)

            if let warning {
                Text(warning)
                    .font(.caption)
                    .foregroundStyle(.red)
            } else {
                Text(definition.helperText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var activeNote: String {
        if let matchingSuggestion = definition.suggestions.first(where: { $0.binding == shortcutManager.binding(for: action) }) {
            return matchingSuggestion.note
        }

        return definition.customBindingNote
    }

    private var definition: ShortcutDefinition {
        ShortcutCatalog.definition(for: action)
    }

    private var binding: Binding<ShortcutBinding?> {
        Binding(
            get: {
                shortcutManager.binding(for: action)
            },
            set: { newBinding in
                shortcutManager.updateBinding(newBinding, for: action)
            }
        )
    }
}
