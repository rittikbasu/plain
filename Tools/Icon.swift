import AppKit

let source = NSImage(contentsOfFile: "Artwork/Plain.png")!
let folder = ".build/Plain.iconset"
try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    for scale in 1...2 {
        let pixels = base * scale
        let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: image)
        NSGraphicsContext.current?.imageInterpolation = .high
        source.draw(in: NSRect(x: 0, y: 0, width: pixels, height: pixels))
        NSGraphicsContext.restoreGraphicsState()
        let suffix = scale == 1 ? "" : "@2x"
        let path = "\(folder)/icon_\(base)x\(base)\(suffix).png"
        try image.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
    }
}
