import SwiftUI
import StowbarCore

/// Search, the grouped cards and the composer. The menu bar and the window both use it.
struct ShelfColumnView<MenuItems: View>: View {
    @Bindable var model: ShelfModel
    let appController: AppController
    var cardLineLimit = 3
    /// Extra commands for the ⋯ menu.
    @ViewBuilder var menuItems: MenuItems

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                ShelfSearchField(model: model)
                ShelfMoreMenu(model: model, appController: appController) { menuItems }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)

            if let storageErrorMessage = model.store.storageErrorMessage {
                ShelfStorageWarningView(message: storageErrorMessage)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
            }

            ShelfCardList(model: model, appController: appController, lineLimit: cardLineLimit)
                .overlay(alignment: .bottom) {
                    if let notice = model.notice {
                        ShelfNoticeView(notice: notice, undo: model.undoDelete)
                            .padding(.bottom, 10)
                    }
                }

            Group {
                if model.selectedItems.isEmpty {
                    ShelfComposer(model: model)
                } else {
                    ShelfSelectionBar(model: model)
                }
            }
            .padding([.horizontal, .bottom], 12)
        }
        .background { QuickCopyShortcuts(model: model) }
        .onKeyPress(.escape) { !ShelfKeyboard.isComposing && model.cancel() ? .handled : .ignored }
    }
}

private struct ShelfSearchField: View {
    @Bindable var model: ShelfModel

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(ShelfStyle.secondaryText)
                .accessibilityHidden(true)

            TextField("Search", text: $model.query.searchText)
                .textFieldStyle(.plain)
                .onSubmit(model.copyHighlighted)
                .onKeyPress(.downArrow) {
                    guard !ShelfKeyboard.isComposing else {
                        return .ignored
                    }
                    model.moveHighlight(by: 1)
                    return .handled
                }
                .onKeyPress(.upArrow) {
                    guard !ShelfKeyboard.isComposing else {
                        return .ignored
                    }
                    model.moveHighlight(by: -1)
                    return .handled
                }

            if !model.query.searchText.isEmpty {
                Button {
                    model.query.searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(ShelfStyle.secondaryText)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 12)
        .frame(height: ShelfStyle.fieldHeight)
        .background(ShelfStyle.card, in: Capsule())
    }
}

private struct ShelfCardList: View {
    let model: ShelfModel
    let appController: AppController
    let lineLimit: Int

    var body: some View {
        let sections = model.sections

        if sections.isEmpty {
            ShelfEmptyView(model: model)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 8) {
                        ForEach(sections) { section in
                            HStack {
                                Text(section.title)
                                    .font(.callout.weight(.semibold))
                                    .foregroundStyle(ShelfStyle.secondaryText)
                                    .accessibilityAddTraits(.isHeader)
                                Spacer()
                                if model.query.scope != .all {
                                    Button("Show All") { model.query.scope = .all }
                                        .buttonStyle(.link)
                                }
                            }
                            .padding(.horizontal, 12)
                            .padding(.top, section.id == sections.first?.id ? 2 : 8)

                            ForEach(section.items) { item in
                                StashCardView(item: item, model: model, appController: appController, lineLimit: lineLimit)
                                    .id(item.id)
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 24)
                }
                .mask {
                    VStack(spacing: 0) {
                        Color.black
                        LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                            .frame(height: 20)
                    }
                }
                .onChange(of: model.highlightedID) { _, id in
                    if let id {
                        proxy.scrollTo(id)
                        if let item = model.store.item(withID: id) {
                            AccessibilityNotification.Announcement(item.displayTitle).post()
                        }
                    }
                }
            }
        }
    }
}

private struct ShelfEmptyView: View {
    let model: ShelfModel

    var body: some View {
        VStack(spacing: 6) {
            Text(title)
                .font(.headline)
            Text(message)
                .font(.callout)
                .foregroundStyle(ShelfStyle.secondaryText)
            if model.query.scope != .all {
                Button("Show All") { model.query.scope = .all }
                    .padding(.top, 4)
            }
        }
        .multilineTextAlignment(.center)
        .padding(24)
    }

    private var title: String {
        if model.store.items.isEmpty {
            return "Nothing stashed yet"
        }
        return model.query.searchText.isEmpty ? "Nothing here yet" : "Nothing matches"
    }

    private var message: String {
        if model.store.items.isEmpty {
            return "Copy some text, then stash it here."
        }
        guard model.query.searchText.isEmpty else {
            return "Try fewer words."
        }
        return model.query.scope == .pinned ? "Choose Pin in a card’s ⋯ menu." : "Move a card here from its ⋯ menu."
    }
}

private struct ShelfNoticeView: View {
    let notice: ShelfModel.Notice
    let undo: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Text(notice.message)
                .foregroundStyle(notice.isError ? ShelfStyle.error : Color.primary)
            if !notice.deleted.isEmpty {
                Button("Undo", action: undo)
                    .buttonStyle(.plain)
                    .foregroundStyle(ShelfStyle.link)
                    .fontWeight(.semibold)
            }
        }
        .font(.callout)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(ShelfStyle.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .shadow(color: .black.opacity(0.22), radius: 9, y: 4)
        .padding(.horizontal, 16)
        .task(id: notice.id) {
            AccessibilityNotification.Announcement(notice.message).post()
        }
    }
}

/// Keeps ⌘1–9 working. Each card shows its own number.
private struct QuickCopyShortcuts: View {
    let model: ShelfModel

    var body: some View {
        ZStack {
            ForEach(model.store.items) { item in
                if let slot = item.pinSlot {
                    Button("") { model.copy(item) }
                        .keyboardShortcut(KeyEquivalent(Character("\(slot)")), modifiers: [.command])
                }
            }
        }
        .frame(width: 0, height: 0)
        .opacity(0)
        .accessibilityHidden(true)
    }
}
