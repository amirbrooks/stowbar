import AppKit
import Observation
import SwiftUI
import StowbarCore

struct ShelfWindowView: View {
    static let minimumSize = CGSize(width: 620, height: 460)
    static let defaultSize = CGSize(width: 960, height: 660)

    let appController: AppController

    var body: some View {
        HStack(spacing: 0) {
            ShelfSidebar(model: appController.windowShelf)
                .frame(width: 200)
                .background(ShelfStyle.sidebar.ignoresSafeArea())

            ShelfColumnView(model: appController.windowShelf, appController: appController, cardLineLimit: 6) {
                EmptyView()
            }
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .frame(minWidth: Self.minimumSize.width, minHeight: Self.minimumSize.height)
        .background(ShelfStyle.panel.ignoresSafeArea())
        .background(
            ShelfWindowAccessor { window in
                appController.shelfPanelController.attach(window: window)
            }
        )
    }
}

private struct ShelfSidebar: View {
    @Bindable var model: ShelfModel

    var body: some View {
        // Scrolls only when there are more groups than fit.
        ViewThatFits(in: .vertical) {
            rows
            ScrollView { rows }
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var rows: some View {
        VStack(spacing: 2) {
            ForEach(model.scopes, id: \.self) { scope in
                row(scope)
            }
        }
        .padding(10)
    }

    private func row(_ scope: ShelfScope) -> some View {
        let isSelected = model.query.scope == scope

        return Button { model.query.scope = scope } label: {
            HStack {
                Text(scope.title)
                    .fontWeight(isSelected ? .semibold : .regular)
                    .lineLimit(1)
                Spacer()
                Text("\(model.count(in: scope))")
                    .monospacedDigit()
                    .foregroundStyle(isSelected ? Color.primary : ShelfStyle.secondaryText)
            }
            .padding(.horizontal, 11)
            .frame(height: 32)
            .background(isSelected ? ShelfStyle.hover : .clear, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct ShelfWindowAccessor: NSViewRepresentable {
    let onResolveWindow: (NSWindow?) -> Void

    final class Coordinator {
        let onResolveWindow: (NSWindow?) -> Void

        init(onResolveWindow: @escaping (NSWindow?) -> Void) {
            self.onResolveWindow = onResolveWindow
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onResolveWindow: onResolveWindow)
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: .zero)
        DispatchQueue.main.async {
            context.coordinator.onResolveWindow(view.window)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            context.coordinator.onResolveWindow(nsView.window)
        }
    }

    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        DispatchQueue.main.async {
            coordinator.onResolveWindow(nil)
        }
    }
}
