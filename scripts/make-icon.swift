import AppKit

let output = URL(fileURLWithPath: CommandLine.arguments[1])

func draw(_ pixels: Int) -> Data {
    let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    let scale = CGFloat(pixels) / 1024
    NSAffineTransform(transform: AffineTransform(scale: scale)).concat()

    NSColor(red: 0.96, green: 0.65, blue: 0.14, alpha: 1).setFill()
    NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185).fill()

    NSColor(red: 0.10, green: 0.12, blue: 0.18, alpha: 1).setFill()
    NSBezierPath(ovalIn: NSRect(x: 362, y: 480, width: 300, height: 300)).fill()
    let stem = NSBezierPath()
    stem.move(to: NSPoint(x: 452, y: 560))
    stem.line(to: NSPoint(x: 572, y: 560))
    stem.line(to: NSPoint(x: 624, y: 244))
    stem.line(to: NSPoint(x: 400, y: 244))
    stem.close()
    stem.fill()

    NSGraphicsContext.restoreGraphicsState()
    return bitmap.representation(using: .png, properties: [:])!
}

try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    try draw(size).write(to: output.appendingPathComponent("icon_\(size)x\(size).png"))
    try draw(size * 2).write(to: output.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
