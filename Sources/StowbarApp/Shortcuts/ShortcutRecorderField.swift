import SwiftUI

struct ShortcutRecorderField: View {
    @Binding var binding: ShortcutBinding?
    @State private var isRecording = false
    @State private var recorderMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Button {
                    recorderMessage = nil
                    isRecording.toggle()
                } label: {
                    HStack {
                        Image(systemName: isRecording ? "keyboard.badge.ellipsis" : "keyboard")
                        Text(isRecording ? "Type Shortcut" : (binding?.displayLabel ?? "Record Shortcut"))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.borderedProminent)

                if binding != nil {
                    Button("Clear") {
                        binding = nil
                        recorderMessage = nil
                        isRecording = false
                    }
                    .buttonStyle(.bordered)
                }
            }

            if isRecording {
                Text("Press a shortcut now. Escape cancels. Delete clears the shortcut.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if let recorderMessage {
                Text(recorderMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            ShortcutRecorderBridge(
                isRecording: $isRecording,
                onCapture: { outcome in
                    switch outcome {
                    case .binding(let capturedBinding):
                        binding = capturedBinding
                        recorderMessage = nil
                        isRecording = false
                    case .clear:
                        binding = nil
                        recorderMessage = nil
                        isRecording = false
                    case .cancel:
                        recorderMessage = nil
                        isRecording = false
                    case .invalid(let message):
                        recorderMessage = message
                    }
                }
            )
            .frame(width: 1, height: 1)
            .opacity(0.01)
        }
    }
}
