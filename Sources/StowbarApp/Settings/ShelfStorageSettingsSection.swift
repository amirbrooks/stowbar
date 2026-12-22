import Observation
import SwiftUI

struct ShelfStorageSettingsSection: View {
    @Bindable var shelfSettings: ShelfSettingsController

    var body: some View {
        Section("Shelf Storage") {
            Stepper(value: $shelfSettings.maxItems, in: 8...1000, step: 8) {
                Text("Keep up to \(shelfSettings.maxItems) unsorted items")
            }

            Picker("Keep unsorted items", selection: $shelfSettings.retentionPolicy) {
                ForEach(ShelfSettingsController.RetentionPolicy.allCases) { policy in
                    Text(policy.title).tag(policy)
                }
            }

            Text("\(shelfSettings.summary) Prompts, pinned items and anything in a group are always kept.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
