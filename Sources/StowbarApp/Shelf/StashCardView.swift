import SwiftUI
import StowbarCore

/// Click the card to copy it. The circle picks several to copy together.
struct StashCardView: View {
    let item: StashItem
    @Bindable var model: ShelfModel
    let appController: AppController
    let lineLimit: Int

    @State private var isHovered = false

    private var isSelected: Bool { model.isSelected(item) }

    var body: some View {
        Group {
            if model.editing?.itemID == item.id {
                StashCardEditor(model: model)
            } else {
                card
            }
        }
        .shelfCard(isHighlighted: isSelected || model.highlightedID == item.id)
    }

    private var card: some View {
        HStack(alignment: .top, spacing: 0) {
            Button { model.toggleSelection(item) } label: {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 16))
                    .foregroundStyle(isSelected ? ShelfStyle.ink : ShelfStyle.secondaryText.opacity(0.8))
                    .frame(width: 40)
                    .padding(.top, 10)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Pick this to copy with others.")
            .accessibilityLabel("Select \(item.displayTitle)")
            .accessibilityAddTraits(isSelected ? .isSelected : [])

            Button { model.copy(item) } label: {
                Text(StashPreview.text(for: item))
                    .lineSpacing(2)
                    .lineLimit(lineLimit)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 10)
                    .padding(.trailing, item.pinSlot == nil ? 14 : 38)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Click to copy. Updated \(item.updatedAt.formatted(.relative(presentation: .named))).")
            .accessibilityHint(ShelfAction.copy.help)
            // VoiceOver can't hover, so the everyday menu actions are also actions on the card.
            .accessibilityActions {
                Button(ShelfAction.edit.title) { model.beginEditing(item) }
                Button((item.isPinned ? ShelfAction.unpin : ShelfAction.pin).title) { model.store.togglePin(item.id) }
                Button(ShelfAction.floatNote.title) { appController.floatNote(item) }
                ForEach(model.groupNames.filter { $0 != item.groupName }, id: \.self) { name in
                    Button("Move to \(name)") { model.move(item, to: name) }
                }
                Button(ShelfAction.delete.title) { model.delete(item) }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .overlay(alignment: .topTrailing) { moreMenu }
        .overlay(alignment: .bottomTrailing) { badge }
        .onHover { isHovered = $0 }
        .contextMenu { itemMenu }
    }

    @ViewBuilder
    private var badge: some View {
        if model.copiedID == item.id {
            Text("Copied")
                .font(.caption.weight(.semibold))
                .foregroundStyle(ShelfStyle.onBadge)
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(ShelfStyle.badge, in: Capsule())
                .padding(8)
        } else if let slot = item.pinSlot {
            Text("⌘\(slot)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(ShelfStyle.secondaryText)
                .padding(10)
        }
    }

    /// Shows for the card under the pointer or picked with the arrow keys.
    private var moreMenu: some View {
        Menu { itemMenu } label: {
            Image(systemName: "ellipsis")
                .frame(width: 26, height: 22)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .background(ShelfStyle.card, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .padding(5)
        .opacity(isHovered || model.highlightedID == item.id ? 1 : 0)
        .help("More")
        .accessibilityLabel("More for \(item.displayTitle)")
    }

    private var itemMenu: some View {
        StashItemMenu(item: item, model: model, appController: appController)
    }
}

private struct StashCardEditor: View {
    @Bindable var model: ShelfModel

    @FocusState private var isTextFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("Title", text: draft.title, prompt: Text("Title (optional)"))
                .textFieldStyle(.plain)
                .fontWeight(.semibold)

            TextEditor(text: draft.text)
                .font(.body)
                .scrollContentBackground(.hidden)
                .frame(height: 130)
                // Lines the text up with the title, past the editor's own inset.
                .padding(.leading, -5)
                .focused($isTextFocused)
                .accessibilityLabel("Text")

            if let errorMessage = model.editing?.errorMessage {
                Text(errorMessage)
                    .font(.callout)
                    .foregroundStyle(ShelfStyle.error)
            }

            HStack {
                Spacer()
                Button("Cancel") { model.editing = nil }
                    .buttonStyle(.borderless)
                Button("Save", action: model.saveEditing)
                    .keyboardShortcut(.return, modifiers: .command)
                    .buttonStyle(ShelfPrimaryButtonStyle())
                    .help("Save (⌘↩)")
            }
        }
        .padding(12)
        .onAppear { isTextFocused = true }
    }

    private var draft: Binding<StashDraft> {
        Binding(
            get: { model.editing?.draft ?? StashDraft(item: StashItem(text: "")) },
            set: { model.editing?.draft = $0 }
        )
    }
}
