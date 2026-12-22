import AppKit
import Foundation

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let iconsetURL = root.appendingPathComponent("Resources/AppIcon.iconset", isDirectory: true)
let icnsURL = root.appendingPathComponent("Resources/AppIcon.icns", isDirectory: false)
let previewURL = root.appendingPathComponent("Resources/AppIcon-preview.png", isDirectory: false)
let shouldWritePreview = CommandLine.arguments.contains("--preview")

try? FileManager.default.removeItem(at: iconsetURL)
try FileManager.default.createDirectory(at: iconsetURL, withIntermediateDirectories: true)

struct IconSpec {
    let filename: String
    let points: CGFloat
    let scale: CGFloat

    var pixels: CGFloat { points * scale }
}

let specs: [IconSpec] = [
    IconSpec(filename: "icon_16x16.png", points: 16, scale: 1),
    IconSpec(filename: "icon_16x16@2x.png", points: 16, scale: 2),
    IconSpec(filename: "icon_32x32.png", points: 32, scale: 1),
    IconSpec(filename: "icon_32x32@2x.png", points: 32, scale: 2),
    IconSpec(filename: "icon_128x128.png", points: 128, scale: 1),
    IconSpec(filename: "icon_128x128@2x.png", points: 128, scale: 2),
    IconSpec(filename: "icon_256x256.png", points: 256, scale: 1),
    IconSpec(filename: "icon_256x256@2x.png", points: 256, scale: 2),
    IconSpec(filename: "icon_512x512.png", points: 512, scale: 1),
    IconSpec(filename: "icon_512x512@2x.png", points: 512, scale: 2),
]

let baseCanvas: CGFloat = 1024

/// Draws into a bitmap of exactly `size` pixels, so a Retina screen can't double it.
func drawIcon(size: CGFloat) -> NSBitmapImageRep {
    let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: Int(size),
        pixelsHigh: Int(size),
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!.retagging(with: .sRGB)!
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)

    NSColor.clear.setFill()
    NSBezierPath(rect: NSRect(x: 0, y: 0, width: size, height: size)).fill()

    // Apple's icon grid: an 824-point tile centred on a 1024-point canvas.
    let scale = size / baseCanvas
    func rounded(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, radius: CGFloat) -> NSBezierPath {
        // Measured from the top left, like the artwork.
        let rect = NSRect(x: x * scale, y: (baseCanvas - y - height) * scale, width: width * scale, height: height * scale)
        return NSBezierPath(roundedRect: rect, xRadius: radius * scale, yRadius: radius * scale)
    }

    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.24)
    shadow.shadowOffset = NSSize(width: 0, height: -10 * scale)
    shadow.shadowBlurRadius = 20 * scale
    shadow.set()
    NSColor(srgbRed: 1, green: 217 / 255, blue: 26 / 255, alpha: 1).setFill()
    rounded(100, 100, 824, 824, radius: 185).fill()
    NSGraphicsContext.restoreGraphicsState()

    // The Stowbar mark: a square on a bar.
    NSColor(srgbRed: 17 / 255, green: 17 / 255, blue: 17 / 255, alpha: 1).setFill()
    rounded(281, 322, 206, 206, radius: 44).fill()
    rounded(281, 598, 462, 87, radius: 35).fill()

    return bitmap
}

func pngData(for bitmap: NSBitmapImageRep) -> Data? {
    bitmap.representation(using: .png, properties: [:])
}

for spec in specs {
    let image = drawIcon(size: spec.pixels)
    let outputURL = iconsetURL.appendingPathComponent(spec.filename, isDirectory: false)
    guard let data = pngData(for: image) else {
        throw NSError(domain: "IconGeneration", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to render \(spec.filename)"])
    }
    try data.write(to: outputURL)
}

if shouldWritePreview {
    let previewImage = drawIcon(size: 1024)
    if let previewData = pngData(for: previewImage) {
        try previewData.write(to: previewURL)
    }
} else {
    try? FileManager.default.removeItem(at: previewURL)
}

let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
process.arguments = ["--convert", "icns", iconsetURL.path, "--output", icnsURL.path]
try process.run()
process.waitUntilExit()

guard process.terminationStatus == 0 else {
    throw NSError(domain: "IconGeneration", code: Int(process.terminationStatus), userInfo: [NSLocalizedDescriptionKey: "iconutil failed"])
}

try? FileManager.default.removeItem(at: iconsetURL)

print(icnsURL.path)
