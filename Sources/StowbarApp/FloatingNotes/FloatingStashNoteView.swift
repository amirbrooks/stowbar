import SwiftUI
import StowbarCore

struct FloatingStashNoteView: View {
    let itemID: StashItem.ID
    let store: ShelfStore
    let copier: StashCopier
    let close: () -> Void

    @State private var draftText = ""
    @State private var errorMessage: String?

    private var item: StashItem? {
        store.item(withID: itemID)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                if let item {
                    Text(item.groupName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer()

                ShelfIconButton(action: .copy) {
                    copier.copy(draftText, from: itemID)
                }

                ShelfIconButton(action: .save, perform: save)
                ShelfIconButton(action: .cancel, perform: close)
            }

            TextEditor(text: $draftText)
                .font(.body.monospaced())
                .scrollContentBackground(.hidden)
                .padding(8)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .accessibilityLabel("Floating stash text")

            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
        .padding(14)
        .frame(minWidth: 320, minHeight: 260)
        .onAppear {
            draftText = item?.text ?? ""
        }
        .onChange(of: item?.text) { oldText, newText in
            // Follow edits made elsewhere unless this note has changes of its own.
            guard let newText, draftText.isEmpty || draftText == oldText else {
                return
            }
            draftText = newText
        }
    }

    private func save() {
        do {
            try store.updateText(itemID, text: draftText)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
