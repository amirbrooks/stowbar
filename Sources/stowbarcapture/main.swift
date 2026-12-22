import CoreGraphics
import Foundation

struct WindowCandidate {
    let number: Int
    let ownerName: String
    let windowName: String
    let bounds: CGRect

    var area: CGFloat {
        bounds.width * bounds.height
    }
}

@main
struct StowbarCaptureTool {
    static func main() {
        let arguments = Array(CommandLine.arguments.dropFirst())
        let ownerName = arguments.first ?? "Stowbar"

        guard let candidate = resolveWindow(ownerName: ownerName) else {
            exit(1)
        }

        let x = Int(candidate.bounds.origin.x.rounded())
        let y = Int(candidate.bounds.origin.y.rounded())
        let width = Int(candidate.bounds.width.rounded())
        let height = Int(candidate.bounds.height.rounded())

        print("\(x),\(y),\(width),\(height)")
    }

    private static func resolveWindow(ownerName: String) -> WindowCandidate? {
        let windowInfo = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
        let candidates = windowInfo.compactMap { info -> WindowCandidate? in
            guard (info[kCGWindowOwnerName as String] as? String) == ownerName else {
                return nil
            }

            guard let bounds = info[kCGWindowBounds as String] as? [String: Any] else {
                return nil
            }

            let rect = CGRect(
                x: (bounds["X"] as? Double) ?? 0,
                y: (bounds["Y"] as? Double) ?? 0,
                width: (bounds["Width"] as? Double) ?? 0,
                height: (bounds["Height"] as? Double) ?? 0
            )
            guard !rect.isEmpty else {
                return nil
            }

            return WindowCandidate(
                number: (info[kCGWindowNumber as String] as? Int) ?? 0,
                ownerName: ownerName,
                windowName: (info[kCGWindowName as String] as? String) ?? "",
                bounds: rect
            )
        }

        let titledWindows = candidates.filter { !$0.windowName.isEmpty }
        if let titledWindow = titledWindows.max(by: { $0.area < $1.area }) {
            return titledWindow
        }

        return candidates.max(by: { $0.area < $1.area })
    }
}
