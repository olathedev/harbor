// Draws Harbor's 1024×1024 app icon to the path given as the first argument.
import AppKit

let px = 1024
let out = CommandLine.arguments.dropFirst().first ?? "icon.png"

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

// macOS icon grid: an 824pt rounded square inside the 1024 canvas.
let tile = NSRect(x: 100, y: 100, width: 824, height: 824)
let shape = NSBezierPath(roundedRect: tile, xRadius: 185, yRadius: 185)

NSGraphicsContext.saveGraphicsState()
let shadow = NSShadow()
shadow.shadowColor = NSColor.black.withAlphaComponent(0.35)
shadow.shadowBlurRadius = 24
shadow.shadowOffset = NSSize(width: 0, height: -12)
shadow.set()
NSColor.black.setFill()
shape.fill()
NSGraphicsContext.restoreGraphicsState()

// Deep sea at the bottom, bright sky-teal at the top.
NSGradient(colors: [
    NSColor(srgbRed: 0.04, green: 0.20, blue: 0.55, alpha: 1),
    NSColor(srgbRed: 0.09, green: 0.50, blue: 0.93, alpha: 1),
    NSColor(srgbRed: 0.33, green: 0.88, blue: 0.88, alpha: 1),
])!.draw(in: shape, angle: 90)

// Waves.
NSGraphicsContext.saveGraphicsState()
shape.addClip()
func wave(baseline: CGFloat, amplitude: CGFloat, phase: CGFloat, alpha: CGFloat) {
    let p = NSBezierPath()
    p.move(to: NSPoint(x: 100, y: 100))
    var x: CGFloat = 100
    while x <= 924 {
        p.line(to: NSPoint(x: x, y: baseline + amplitude * sin((x / 824) * .pi * 4 + phase)))
        x += 4
    }
    p.line(to: NSPoint(x: 924, y: 100))
    p.close()
    NSColor.white.withAlphaComponent(alpha).setFill()
    p.fill()
}
wave(baseline: 330, amplitude: 22, phase: 0, alpha: 0.09)
wave(baseline: 260, amplitude: 18, phase: 1.6, alpha: 0.11)
NSGraphicsContext.restoreGraphicsState()

// The ferry, tinted white.
let config = NSImage.SymbolConfiguration(pointSize: 360, weight: .semibold)
let symbol = NSImage(systemSymbolName: "ferry.fill", accessibilityDescription: nil)!.withSymbolConfiguration(config)!
let white = NSImage(size: symbol.size, flipped: false) { rect in
    symbol.draw(in: rect)
    NSColor.white.set()
    rect.fill(using: .sourceAtop)
    return true
}
let s = symbol.size
NSGraphicsContext.saveGraphicsState()
let glow = NSShadow()
glow.shadowColor = NSColor(srgbRed: 0.02, green: 0.15, blue: 0.45, alpha: 0.45)
glow.shadowBlurRadius = 20
glow.shadowOffset = NSSize(width: 0, height: -8)
glow.set()
white.draw(in: NSRect(x: (CGFloat(px) - s.width) / 2, y: 470 - s.height / 2, width: s.width, height: s.height))
NSGraphicsContext.restoreGraphicsState()

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("Wrote \(out)")
