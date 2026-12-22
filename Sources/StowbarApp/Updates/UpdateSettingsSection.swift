import Observation
import SwiftUI

struct UpdateSettingsSection: View {
    @Bindable var updater: UpdaterState

    var body: some View {
        Section("Updates") {
            if updater.isAvailable {
                Toggle("Automatically check for updates", isOn: $updater.automaticallyChecksForUpdates)

                Toggle("Automatically download updates", isOn: $updater.automaticallyDownloadsUpdates)
                    .disabled(!updater.automaticallyChecksForUpdates)

                Button("Check for Updates…") {
                    updater.checkForUpdates()
                }
                .disabled(!updater.canCheckForUpdates)

                if updater.isUpdateReadyToInstall {
                    Text("An update has been downloaded and is ready to install.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } else if let availabilityMessage = updater.availabilityMessage {
                Text(availabilityMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
