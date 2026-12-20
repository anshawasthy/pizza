// Builds Pizza's app icon from Resources/logo.png: a pizza full of slices, since every terminal tab is a slice.
// The art is cropped to the pizza and set on a white macOS icon plate (the art's own background is white).
// Run: swift scripts/make-icon.swift  (writes Resources/Pizza.icns and Resources/Pizza.png)
import AppKit

let root = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().deletingLastPathComponent()
let resources = root.appendingPathComponent("Resources")
guard let source = NSBitmapImageRep(data: try! Data(contentsOf: resources.appendingPathComponent("logo.png"))),
      let art = source.cgImage else { fatalError("Resources/logo.png is not a readable image") }

// the pizza's bounding box: every pixel that is not near-white
var (minX, minY, maxX, maxY) = (source.pixelsWide, source.pixelsHigh, 0, 0)
for y in stride(from: 0, to: source.pixelsHigh, by: 2) {
    for x in stride(from: 0, to: source.pixelsWide, by: 2) {
        guard let c = source.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
        if min(c.redComponent, c.greenComponent, c.blueComponent) < 0.9 {
            (minX, minY, maxX, maxY) = (min(minX, x), min(minY, y), max(maxX, x), max(maxY, y))
        }
    }
}
let side = CGFloat(max(maxX - minX, maxY - minY))
let crop = CGRect(x: CGFloat(minX + maxX) / 2 - side / 2, y: CGFloat(minY + maxY) / 2 - side / 2, width: side, height: side)
let pizza = art.cropping(to: crop.integral)! // image rows run top-down, like the scan above

func draw(size: Int) -> Data {
    let k = CGFloat(size) / 1024 // design on Apple's 1024 icon grid
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let c = NSGraphicsContext(bitmapImageRep: rep)!.cgContext
    c.scaleBy(x: k, y: k)
    c.interpolationQuality = .high
    let plate = CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), cornerWidth: 185, cornerHeight: 185, transform: nil)
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: -10), blur: 30, color: CGColor(gray: 0, alpha: 0.3))
    c.addPath(plate); c.setFillColor(.white); c.fillPath()
    c.restoreGState()
    c.addPath(plate); c.clip()
    c.draw(pizza, in: CGRect(x: 152, y: 152, width: 720, height: 720)) // the pizza, with a little white around it
    return rep.representation(using: .png, properties: [:])!
}

let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("Pizza.iconset")
try? FileManager.default.removeItem(at: iconset)
try! FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    try! draw(size: base).write(to: iconset.appendingPathComponent("icon_\(base)x\(base).png"))
    try! draw(size: base * 2).write(to: iconset.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
}
try! draw(size: 1024).write(to: resources.appendingPathComponent("Pizza.png"))
let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", iconset.path, "-o", resources.appendingPathComponent("Pizza.icns").path]
try! p.run(); p.waitUntilExit()
print(p.terminationStatus == 0 ? "wrote Resources/Pizza.icns and Resources/Pizza.png" : "iconutil failed")
