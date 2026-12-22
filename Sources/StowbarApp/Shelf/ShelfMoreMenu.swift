import SwiftUI
import StowbarCore

/// Everything about the shelf that isn't needed every day.
struct ShelfMoreMenu<MenuItems: View>: View {
    @Bindable var model: ShelfModel
    let appController: AppController
    @ViewBuilder var menuItems: MenuItems

    @State private var isConfirmingClear = false

    var body: some View {
        Menu {
            Picker("Show", selection: $model.query.scope) {
                ForEach(model.scopes, id: \.self) { scope in
                    Text(scope.title).tag(scope)
                }
            }
            .pickerStyle(.menu)

            Picker("Sort By", selection: $model.query.sort) {
                ForEach(ShelfItemSort.allCases) { sort in
                    Text(sort.title).tag(sort)
                }
            }
            .pickerStyle(.menu)

            Divider()

            Button { model.stashClipboard(asPlainText: true) } label: { ShelfAction.stashPlainText.label }
                .disabled(!model.store.isStorageAvailable)
            Button { appController.promptPicker.show() } label: { ShelfAction.openPicker.label }

            Button(role: .destructive) { isConfirmingClear = true } label: { ShelfAction.clearUnsorted.label }
                .disabled(!model.store.isStorageAvailable || model.cleanupCount == 0)

            menuItems
        } label: {
            Image(systemName: "ellipsis")
                .frame(width: ShelfStyle.fieldHeight, height: ShelfStyle.fieldHeight)
                .contentShape(Circle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .background(ShelfStyle.card, in: Circle())
        .help("More")
        .accessibilityLabel("More")
        .confirmationDialog(
            "Delete \(model.cleanupCount) unsorted \(model.cleanupCount == 1 ? "item" : "items")?",
            isPresented: $isConfirmingClear,
            titleVisibility: .visible
        ) {
            Button("Delete Unsorted Items", role: .destructive, action: model.deleteUnsorted)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This can’t be undone. Prompts, pinned items and everything in a group will stay.")
        }
    }
}
