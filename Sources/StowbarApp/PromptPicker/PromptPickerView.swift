import SwiftUI
import StowbarCore

struct PromptPickerView: View {
    static let size = CGSize(width: 680, height: 420)

    @Bindable var model: PromptPickerModel

    var body: some View {
        PromptPickerSearchView(model: model)
        .frame(width: Self.size.width, height: Self.size.height)
        .background(ShelfStyle.panel)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
        )
    }
}

private struct PromptPickerSearchView: View {
    @Bindable var model: PromptPickerModel

    @FocusState private var isSearchFocused: Bool

    var body: some View {
        let results = model.results
        let selected = model.selectedItem

        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: "magnifyingglass")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)

                TextField("Search by title, text or #tag", text: $model.searchText)
                    .textFieldStyle(.plain)
                    .font(.title3)
                    .focused($isSearchFocused)
                    .accessibilityLabel("Search prompts")

                Picker("Search in", selection: $model.scope) {
                    ForEach(PromptPickerModel.Scope.allCases) { scope in
                        Text(scope.title).tag(scope)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                .help("Switch between prompts and all items (⌘E).")
            }
            .padding(.horizontal, 16)
            .frame(height: 56)

            Divider()

            if results.isEmpty {
                emptyState
            } else {
                HStack(spacing: 0) {
                    resultList(results, selected: selected)
                        .frame(width: 270)
                    Divider()
                    PromptPickerPreview(item: selected)
                }
            }

            Divider()

            PromptPickerFooter(
                hints: "↑↓ Choose   ⌘E \(model.scope == .prompts ? "All items" : "Prompts")   esc Close",
                actionTitle: "Copy ↩",
                isEnabled: selected != nil
            ) {
                if let selected {
                    model.pick(selected)
                }
            }
        }
        .task {
            isSearchFocused = true
        }
        .onChange(of: selected?.id) {
            if let selected {
                AccessibilityNotification.Announcement(selected.displayTitle).post()
            }
        }
    }

    private func resultList(_ results: [StashItem], selected: StashItem?) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(results) { item in
                        PromptPickerRow(item: item, isSelected: item.id == selected?.id) {
                            if item.id == selected?.id {
                                model.pick(item)
                            } else {
                                model.select(item)
                            }
                        }
                        .id(item.id)
                    }
                }
                .padding(8)
            }
            .onChange(of: selected?.id) { _, id in
                if let id {
                    proxy.scrollTo(id)
                }
            }
        }
    }

    private var emptyState: some View {
        let hasNoPrompts = model.scope == .prompts && !model.hasPrompts

        return VStack(spacing: 8) {
            Text(hasNoPrompts ? "No prompts yet" : "No matches")
                .font(.headline)
            Text(
                hasNoPrompts
                    ? "Save one from the shelf by choosing Prompts under the text box."
                    : "Try fewer words or a different tag."
            )
            .font(.callout)
            .foregroundStyle(.secondary)

            if model.scope == .prompts {
                Button("Search All Items") {
                    model.scope = .everything
                }
                .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct PromptPickerRow: View {
    let item: StashItem
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(item.displayTitle)
                        .fontWeight(isSelected ? .semibold : .regular)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    if let slot = item.pinSlot {
                        Text("⌘\(slot)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }

                if !item.tags.isEmpty {
                    Text(item.tags.map { "#\($0)" }.joined(separator: " "))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isSelected ? Color.primary.opacity(0.16) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusable(false)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct PromptPickerPreview: View {
    let item: StashItem?

    var body: some View {
        ScrollView {
            if let item {
                Text(StashPreview.text(for: item, lineLimit: 60))
                    .lineSpacing(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityLabel("Preview")
    }
}

private struct PromptPickerFooter: View {
    let hints: String
    let actionTitle: String
    let isEnabled: Bool
    let action: () -> Void

    var body: some View {
        HStack {
            Text(hints)
                .font(.caption)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Spacer()
            Button(actionTitle, action: action)
                .disabled(!isEnabled)
        }
        .padding(.horizontal, 16)
        .frame(height: 44)
    }
}
