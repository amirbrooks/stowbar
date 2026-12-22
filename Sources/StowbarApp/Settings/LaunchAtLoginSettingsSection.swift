import Observation
import SwiftUI

struct LaunchAtLoginSettingsSection: View {
    @Bindable var launchAtLogin: LaunchAtLoginState

    var body: some View {
        Section("Launch at Login") {
            Toggle("Open Stowbar when you log in", isOn: $launchAtLogin.isEnabled)
                .toggleStyle(.checkbox)

            Text(summaryText)
                .font(.caption)
                .foregroundStyle(.secondary)

            if launchAtLogin.requiresApproval {
                Button("Open Login Items in System Settings") {
                    launchAtLogin.openSystemSettings()
                }
            }

            if let errorMessage = launchAtLogin.errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
        .onAppear {
            launchAtLogin.reloadStatus()
        }
    }

    private var summaryText: String {
        if let statusMessage = launchAtLogin.statusMessage {
            return statusMessage
        }

        return "Keep Stowbar ready in the menu bar after restart."
    }
}
