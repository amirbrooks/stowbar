import Foundation

enum ShortcutAction: String, CaseIterable, Identifiable {
    case quickOpen
    case stashClipboard
    case promptPicker

    var id: String { rawValue }

    var definition: ShortcutDefinition {
        switch self {
        case .quickOpen:
            ShortcutCatalog.quickOpen
        case .stashClipboard:
            ShortcutCatalog.stashClipboard
        case .promptPicker:
            ShortcutCatalog.promptPicker
        }
    }
}

struct ShortcutSuggestion: Identifiable, Hashable {
    let id: String
    let title: String
    let note: String
    let binding: ShortcutBinding?
}
