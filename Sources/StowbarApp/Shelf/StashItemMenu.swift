import SwiftUI
import StowbarCore

/// Every action for one item. Used by both the card's ⋯ menu and its context menu.
struct StashItemMenu: View {
    let item: StashItem
    let model: ShelfModel
    let appController: AppController

    private var store: ShelfStore { model.store }

    var body: some View {
        Button { model.copy(item) } label: { ShelfAction.copy.label }
        Button { model.beginEditing(item) } label: { ShelfAction.edit.label }
        Button { store.togglePin(item.id) } label: {
            (item.isPinned ? ShelfAction.unpin : ShelfAction.pin).label
        }
        GroupMenu(names: model.groupNames, selected: item.groupName, choose: { model.move(item, to: $0) }) {
            ShelfAction.move.label
        }

        Divider()

        Button { appController.floatNote(item) } label: { ShelfAction.floatNote.label }
        Menu {
            ForEach(1...9, id: \.self) { slot in
                Button { store.assignPinSlot(item.id, slot: slot) } label: {
                    if item.pinSlot == slot {
                        Label("⌘\(slot)", systemImage: "checkmark")
                    } else {
                        Text("⌘\(slot)")
                    }
                }
            }
        } label: {
            ShelfAction.pinSlot.label
        }

        Divider()

        Button(role: .destructive) { model.delete(item) } label: { ShelfAction.delete.label }
    }
}
