import SwiftUI
import StowbarCore

/// One box for typing something new or stashing what was just copied.
struct ShelfComposer: View {
    @Bindable var model: ShelfModel

    private var isEmpty: Bool { model.composerText.allSatisfy(\.isWhitespace) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("Add a note or a prompt", text: $model.composerText, prompt: Text(""), axis: .vertical)
                .textFieldStyle(.plain)
                .lineLimit(1...5)
                .onSubmit(model.saveComposerText)
                .onKeyPress(keys: [.return]) { press in
                    guard press.modifiers == .shift, !ShelfKeyboard.isComposing else {
                        return .ignored
                    }
                    NSApp.sendAction(#selector(NSResponder.insertNewlineIgnoringFieldEditor), to: nil, from: nil)
                    return .handled
                }
                .overlay(alignment: .topLeading) {
                    // A multi-line field draws its own placeholder as dark as typed text.
                    if model.composerText.isEmpty {
                        Text("Add a note or a prompt")
                            .foregroundStyle(ShelfStyle.secondaryText)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }

            HStack {
                GroupMenu(names: model.destinationNames, selected: model.destination, choose: model.chooseDestination) {
                    Text(model.destination)
                        .foregroundStyle(ShelfStyle.secondaryText)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .help("Choose where new items go.")
                .accessibilityLabel("Save to \(model.destination)")

                Spacer()

                Group {
                    if isEmpty {
                        Button("Stash Clipboard") { model.stashClipboard() }
                            .help(ShelfAction.stashClipboard.help)
                    } else {
                        Button("Save", action: model.saveComposerText)
                    }
                }
                .buttonStyle(ShelfPrimaryButtonStyle())
            }
            .disabled(!model.store.isStorageAvailable)
        }
        .padding(.leading, 14)
        .padding([.vertical, .trailing], 10)
        .shelfCard()
    }
}

struct ShelfSelectionBar: View {
    let model: ShelfModel

    var body: some View {
        let count = model.selectedItems.count

        HStack {
            Text("\(count) selected")
                .fontWeight(.semibold)
            Spacer()
            Button("Clear", action: model.clearSelection)
                .buttonStyle(.borderless)
            Button(count == 1 ? "Copy" : "Copy Together", action: model.copySelection)
                .buttonStyle(ShelfPrimaryButtonStyle())
                .help("Copy these as one text, in the order you picked them.")
        }
        .padding(.leading, 14)
        .padding([.vertical, .trailing], 12)
        .shelfCard()
    }
}

/// Picks a group, or names a new one.
struct GroupMenu<MenuLabel: View>: View {
    let names: [String]
    let selected: String
    let choose: (String) -> Void
    @ViewBuilder var label: MenuLabel

    var body: some View {
        Menu {
            ForEach(names, id: \.self) { name in
                Button { choose(name) } label: {
                    if name == selected {
                        Label(name, systemImage: "checkmark")
                    } else {
                        Text(name)
                    }
                }
            }
            Divider()
            Button("New Group…") {
                if let name = NewGroupPrompt.run() {
                    choose(name)
                }
            }
        } label: {
            label
        }
    }
}

/// A plain alert, because the menu-bar popover closes around a SwiftUI sheet.
@MainActor
enum NewGroupPrompt {
    static func run() -> String? {
        let alert = NSAlert()
        alert.messageText = "New Group"
        alert.addButton(withTitle: "Create")
        alert.addButton(withTitle: "Cancel")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 220, height: 24))
        field.placeholderString = "Name"
        field.setAccessibilityLabel("Group name")
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        NSApp.activate(ignoringOtherApps: true)
        return alert.runModal() == .alertFirstButtonReturn ? field.stringValue : nil
    }
}
