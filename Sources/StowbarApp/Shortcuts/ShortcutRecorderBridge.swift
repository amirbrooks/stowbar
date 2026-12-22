import AppKit
import SwiftUI

struct ShortcutRecorderBridge: NSViewRepresentable {
    @Binding var isRecording: Bool
    let onCapture: (ShortcutCaptureOutcome) -> Void

    func makeNSView(context: Context) -> ShortcutCaptureResponderView {
        let view = ShortcutCaptureResponderView()
        view.onCapture = onCapture
        return view
    }

    func updateNSView(_ nsView: ShortcutCaptureResponderView, context: Context) {
        nsView.onCapture = onCapture
        nsView.isRecording = isRecording

        guard isRecording, let window = nsView.window else {
            return
        }

        DispatchQueue.main.async {
            guard nsView.isRecording, window.firstResponder !== nsView else {
                return
            }
            window.makeFirstResponder(nsView)
        }
    }
}

final class ShortcutCaptureResponderView: NSView {
    var isRecording = false
    var onCapture: ((ShortcutCaptureOutcome) -> Void)?

    override var acceptsFirstResponder: Bool {
        true
    }

    override func keyDown(with event: NSEvent) {
        guard isRecording else {
            super.keyDown(with: event)
            return
        }

        onCapture?(ShortcutCapture.capture(from: event))
    }
}
