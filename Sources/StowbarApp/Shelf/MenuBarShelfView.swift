import SwiftUI
import StowbarCore

struct MenuBarShelfView: View {
    static let size = CGSize(width: 348, height: 600)

    let appController: AppController

    var body: some View {
        VStack(spacing: 0) {
            ShelfColumnView(model: appController.menuShelf, appController: appController) {
                Divider()

                Button { appController.showShelfPanel() } label: { ShelfAction.openShelf.label }
                SettingsLink {
                    Label("Settings…", systemImage: "gearshape")
                }
                if appController.updater.isAvailable {
                    Button("Check for Updates…") {
                        appController.updater.checkForUpdates()
                    }
                    .disabled(!appController.updater.canCheckForUpdates)
                }

                Divider()

                Button("Quit Stowbar") {
                    NSApplication.shared.terminate(nil)
                }
            }

            if appController.updater.isUpdateReadyToInstall {
                Button("Install Downloaded Update…") {
                    appController.updater.checkForUpdates()
                }
                .padding(.bottom, 12)
            }

            if let warning = appController.shortcuts.warningSummary {
                Text(warning)
                    .font(.callout)
                    .foregroundStyle(ShelfStyle.error)
                    .padding([.horizontal, .bottom], 12)
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .background(ShelfStyle.panel)
    }
}
