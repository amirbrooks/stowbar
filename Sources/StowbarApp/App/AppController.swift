import AppKit
import Foundation
import Observation
import StowbarCore

@MainActor
@Observable
final class AppController {
    let store: ShelfStore
    let pasteboardClient: PasteboardClient
    let copier: StashCopier
    let stasher: ClipboardStasher
    let menuShelf: ShelfModel
    let windowShelf: ShelfModel
    let shelfSettings: ShelfSettingsController
    let shelfPanelController: ShelfPanelController
    let floatingNotes: FloatingNotePanelController
    let promptPicker: PromptPickerController
    let shortcuts: ShortcutManager
    let launchAtLogin: LaunchAtLoginState
    let updater: UpdaterState
    let launchConfiguration: LaunchConfiguration

    @ObservationIgnored
    private var mutationObserver: NSObjectProtocol?
    @ObservationIgnored
    private var applicationDidBecomeActiveObserver: NSObjectProtocol?
    @ObservationIgnored
    private var cleanupTimer: Timer?
    @ObservationIgnored
    private var demoWindowController: DemoWindowController?
    @ObservationIgnored
    private let shelfConfigurationPersistence: JSONStashConfigurationPersistence

    init(
        store: ShelfStore,
        launchConfiguration: LaunchConfiguration,
        pasteboardClient: PasteboardClient = PasteboardClient()
    ) {
        let updater = UpdaterState()
        // Demo runs must never read or save the user's own settings.
        let livePersistence = launchConfiguration.usesDemoStore ? nil : try? JSONStashConfigurationPersistence.live()
        let shelfConfigurationPersistence = livePersistence
            ?? JSONStashConfigurationPersistence(
                fileURL: URL(fileURLWithPath: NSTemporaryDirectory())
                    .appendingPathComponent("stowbar-configuration.json", isDirectory: false)
            )
        let copier = StashCopier(store: store, pasteboard: pasteboardClient)
        let stasher = ClipboardStasher(store: store, pasteboard: pasteboardClient)
        self.store = store
        self.copier = copier
        self.stasher = stasher
        self.menuShelf = ShelfModel(store: store, copier: copier, stasher: stasher)
        self.windowShelf = ShelfModel(store: store, copier: copier, stasher: stasher)
        self.shelfConfigurationPersistence = shelfConfigurationPersistence
        self.launchConfiguration = launchConfiguration
        self.pasteboardClient = pasteboardClient
        self.shelfPanelController = ShelfPanelController(
            launchConfiguration: launchConfiguration
        )
        self.floatingNotes = FloatingNotePanelController()
        self.promptPicker = PromptPickerController(store: store) { item in
            copier.copy(item.text, from: item.id)
        }
        self.shelfSettings = ShelfSettingsController(
            configuration: store.configuration,
            persistence: shelfConfigurationPersistence,
            onChange: { [weak store] configuration in
                Task { @MainActor in
                    store?.updateConfiguration(configuration)
                }
            }
        )
        self.shortcuts = ShortcutManager()
        self.launchAtLogin = LaunchAtLoginState()
        self.updater = updater

        if !launchConfiguration.usesDemoStore {
            installMutationObserver()
            removeExpiredItemsHourly()
        }
        installApplicationDidBecomeActiveObserver()
        if !launchConfiguration.usesStandaloneWindowScene {
            shortcuts.connectHotKeys([
                .quickOpen: { [weak self] in
                    self?.toggleShelfPanel()
                },
                .stashClipboard: { [weak self] in
                    self?.stashClipboardOrBeep()
                },
                .promptPicker: { [weak self] in
                    self?.promptPicker.toggle()
                },
            ])
        }

        if launchConfiguration.usesStandaloneWindowScene {
            let demoWindowController = DemoWindowController(appController: self)
            self.demoWindowController = demoWindowController
            DispatchQueue.main.async {
                demoWindowController.show()
            }
        }

        DispatchQueue.main.async { [weak self] in
            self?.restoreFloatingNotes()
        }
    }

    func showShelfPanel() {
        shelfPanelController.show()
    }

    func toggleShelfPanel() {
        shelfPanelController.toggle()
    }

    /// For shortcuts and menu commands, which have nowhere to show a message.
    func stashClipboardOrBeep() {
        if stasher.stash() != nil {
            NSSound.beep()
        }
    }

    func floatNote(_ item: StashItem) {
        floatingNotes.show(
            item: item,
            store: store,
            copier: copier
        )
    }

    private func restoreFloatingNotes() {
        for item in store.items where item.isFloating {
            floatNote(item)
        }
    }

    private func removeExpiredItemsHourly() {
        store.removeExpiredItems()
        cleanupTimer = Timer.scheduledTimer(withTimeInterval: 60 * 60, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.store.removeExpiredItems() }
        }
    }

    private func installMutationObserver() {
        mutationObserver = DistributedNotificationCenter.default().addObserver(
            forName: StashAutomation.mutationNotificationName,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                if let configuration = try? self.shelfConfigurationPersistence.load() {
                    self.shelfSettings.applyExternal(configuration)
                    self.store.updateConfiguration(configuration)
                } else {
                    self.store.reload()
                }
            }
        }
    }

    private func installApplicationDidBecomeActiveObserver() {
        applicationDidBecomeActiveObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.launchAtLogin.reloadStatus()
            }
        }
    }

}
