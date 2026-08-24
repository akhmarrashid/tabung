import AppKit
import Foundation

// Small utility to generate a simple, opaque 1024x1024 app icon
// (three ascending "savings" bars on a teal gradient) and write it
// into the asset catalog. Run from the project root:
//   swift scripts/GenerateIcon.swift

let size = 1024
guard let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: size,
    pixelsHigh: size,
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
) else { fatalError("Could not create bitmap") }

let ctx = NSGraphicsContext(bitmapImageRep: rep)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = ctx

let rect = NSRect(x: 0, y: 0, width: size, height: size)

// Full-bleed teal gradient background (no transparency).
let gradient = NSGradient(colors: [
    NSColor(red: 0.05, green: 0.62, blue: 0.58, alpha: 1.0),
    NSColor(red: 0.00, green: 0.28, blue: 0.38, alpha: 1.0)
])!
gradient.draw(in: rect, angle: -90)

// Three ascending rounded bars — the "savings pot" metaphor.
let barColor = NSColor.white.withAlphaComponent(0.94)
let bars: [(x: CGFloat, w: CGFloat, h: CGFloat)] = [
    (210, 150, 300),
    (430, 150, 455),
    (650, 150, 560)
]
for bar in bars {
    let baseline: CGFloat = 215
    let y = CGFloat(size) - baseline - bar.h
    let path = NSBezierPath(
        roundedRect: NSRect(x: bar.x, y: y, width: bar.w, height: bar.h),
        xRadius: 62,
        yRadius: 62
    )
    barColor.setFill()
    path.fill()
}

ctx.flushGraphics()
NSGraphicsContext.restoreGraphicsState()

guard let data = rep.representation(using: .png, properties: [:]) else {
    fatalError("Could not encode PNG")
}

let outURL = URL(fileURLWithPath: "Tabung/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png")
try data.write(to: outURL)
print("Wrote \(outURL.path)")
