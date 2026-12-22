import AppKit
import SwiftUI
import StowbarCore

@MainActor
final class DemoWindowController: NSWindowController {
    private let screenshotOutputURL: URL?

    init(appController: AppController) {
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: ShelfWindowView.defaultSize),
            styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        switch appController.launchConfiguration.screenshotSurface {
        case .shelf:
            window.contentView = NSHostingView(
                rootView: ShelfWindowView(appController: appController)
                    .environment(\.controlActiveState, .key)
            )
        case .menu:
            window.styleMask = [.borderless]
            let hostingView = NSHostingView(
                rootView: MenuBarShelfView(appController: appController)
                    .environment(\.controlActiveState, .key)
            )
            window.contentView = hostingView
            window.setContentSize(hostingView.fittingSize)
            window.appearance = appController.launchConfiguration.forcedAppearance.flatMap(NSAppearance.init(named:))
        case .picker:
            window.styleMask = [.borderless]
            window.contentView = NSHostingView(
                rootView: PromptPickerView(
                    model: PromptPickerModel(store: appController.store, onCopy: { _ in }, onClose: {})
                )
            )
            window.setContentSize(PromptPickerView.size)
            window.appearance = appController.launchConfiguration.forcedAppearance.flatMap(NSAppearance.init(named:))
        }
        window.isReleasedWhenClosed = false
        window.center()
        self.screenshotOutputURL = appController.launchConfiguration.screenshotOutputURL

        super.init(window: window)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        nil
    }

    func show() {
        guard let screenshotOutputURL else {
            showWindow(nil)
            window?.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        // Never takes focus, or whatever is being typed in another app would land in the picture.
        window?.orderFrontRegardless()

        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            do {
                try self?.writeContentSnapshot(to: screenshotOutputURL)
            } catch {
                FileHandle.standardError.write(
                    Data("Could not write Stowbar snapshot: \(error.localizedDescription)\n".utf8)
                )
            }
        }
    }

    private func writeContentSnapshot(to outputURL: URL) throws {
        guard let contentView = window?.contentView else {
            throw SnapshotError.missingContentView
        }

        contentView.layoutSubtreeIfNeeded()
        contentView.displayIfNeeded()

        guard let bitmap = contentView.bitmapImageRepForCachingDisplay(in: contentView.bounds) else {
            throw SnapshotError.couldNotCreateBitmap
        }

        contentView.cacheDisplay(in: contentView.bounds, to: bitmap)
        guard let pngData = bitmap.representation(using: .png, properties: [:]) else {
            throw SnapshotError.couldNotEncodePNG
        }

        try FileManager.default.createDirectory(
            at: outputURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try pngData.write(to: outputURL, options: .atomic)
    }
}

private enum SnapshotError: LocalizedError {
    case missingContentView
    case couldNotCreateBitmap
    case couldNotEncodePNG

    var errorDescription: String? {
        switch self {
        case .missingContentView:
            "The demo window has no content view."
        case .couldNotCreateBitmap:
            "The demo window could not create a bitmap representation."
        case .couldNotEncodePNG:
            "The demo window bitmap could not be encoded as PNG."
        }
    }
}
