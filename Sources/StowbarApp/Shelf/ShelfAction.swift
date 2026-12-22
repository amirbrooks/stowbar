import SwiftUI

enum ShelfAction {
    case stashClipboard
    case stashPlainText
    case openPicker
    case openShelf
    case clearUnsorted
    case copy
    case edit
    case save
    case cancel
    case pin
    case unpin
    case pinSlot
    case move
    case floatNote
    case delete

    var title: LocalizedStringKey {
        switch self {
        case .stashClipboard:
            return "Stash Clipboard"
        case .stashPlainText:
            return "Stash as Plain Text"
        case .openPicker:
            return "Open Prompt Picker"
        case .openShelf:
            return "Open Shelf"
        case .clearUnsorted:
            return "Delete Unsorted Items…"
        case .copy:
            return "Copy"
        case .edit:
            return "Edit"
        case .save:
            return "Save"
        case .cancel:
            return "Cancel"
        case .pin:
            return "Pin"
        case .unpin:
            return "Unpin"
        case .pinSlot:
            return "Quick Copy Shortcut"
        case .move:
            return "Move to Group"
        case .floatNote:
            return "Open as Floating Note"
        case .delete:
            return "Delete"
        }
    }

    var label: some View {
        Label(title, systemImage: systemImage)
    }

    var systemImage: String {
        switch self {
        case .stashClipboard:
            return "plus.square.on.square"
        case .stashPlainText:
            return "textformat"
        case .openPicker:
            return "text.magnifyingglass"
        case .openShelf:
            return "rectangle.on.rectangle"
        case .clearUnsorted:
            return "clear"
        case .copy:
            return "doc.on.clipboard"
        case .edit:
            return "pencil"
        case .save:
            return "checkmark"
        case .cancel:
            return "xmark"
        case .pin:
            return "pin"
        case .unpin:
            return "pin.slash"
        case .pinSlot:
            return "number.square"
        case .move:
            return "folder"
        case .floatNote:
            return "macwindow.on.rectangle"
        case .delete:
            return "trash"
        }
    }

    var help: LocalizedStringKey {
        switch self {
        case .stashClipboard:
            return "Save the current clipboard text to Stowbar."
        case .copy:
            return "Copy this to the clipboard."
        case .save:
            return "Save your changes."
        case .cancel:
            return "Discard your changes."
        default:
            return title
        }
    }
}

struct ShelfIconButton: View {
    let action: ShelfAction
    var role: ButtonRole?
    let perform: () -> Void

    var body: some View {
        Button(role: role, action: perform) {
            action.label
                .labelStyle(.iconOnly)
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .help(action.help)
        .accessibilityLabel(action.title)
    }
}
