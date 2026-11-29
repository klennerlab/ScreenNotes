// Erzeugt Resources/AppIcon.icns – einmalig: swift tools/make-icon.swift
import AppKit

func render(_ px: Int) -> Data {
    let s = CGFloat(px)
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let ctx = NSGraphicsContext.current!.cgContext

    // Hintergrund: warmes Kork-/Schreibtisch-Beige
    let bg = NSBezierPath(roundedRect: NSRect(x: s * 0.1, y: s * 0.1, width: s * 0.8, height: s * 0.8),
                          xRadius: s * 0.18, yRadius: s * 0.18)
    NSGradient(colors: [NSColor(srgbRed: 0.93, green: 0.90, blue: 0.85, alpha: 1),
                        NSColor(srgbRed: 0.84, green: 0.79, blue: 0.72, alpha: 1)])!.draw(in: bg, angle: -90)

    func note(_ color: NSColor, x: CGFloat, y: CGFloat, w: CGFloat, angle: CGFloat) {
        ctx.saveGState()
        ctx.translateBy(x: s * x, y: s * y)
        ctx.rotate(by: angle * .pi / 180)
        let r = NSRect(x: -s * w / 2, y: -s * w / 2, width: s * w, height: s * w)
        let curl = s * w * 0.1
        let p = NSBezierPath()
        p.move(to: NSPoint(x: r.minX, y: r.maxY))
        p.line(to: NSPoint(x: r.maxX, y: r.maxY))
        p.line(to: NSPoint(x: r.maxX, y: r.minY + curl))
        p.curve(to: NSPoint(x: r.maxX - curl, y: r.minY), controlPoint1: NSPoint(x: r.maxX - curl * 0.2, y: r.minY + curl * 0.2),
                controlPoint2: NSPoint(x: r.maxX - curl * 0.5, y: r.minY))
        p.line(to: NSPoint(x: r.minX, y: r.minY + s * 0.004))
        p.close()
        ctx.setShadow(offset: CGSize(width: s * 0.004, height: -s * 0.018), blur: s * 0.035,
                      color: NSColor.black.withAlphaComponent(0.35).cgColor)
        color.setFill(); p.fill()
        ctx.setShadow(offset: .zero, blur: 0)
        NSColor.black.withAlphaComponent(0.04).setFill()
        NSRect(x: r.minX, y: r.maxY - s * w * 0.13, width: r.width, height: s * w * 0.13).fill()
        ctx.restoreGState()
    }

    note(NSColor(srgbRed: 1.0, green: 0.65, blue: 0.80, alpha: 1), x: 0.40, y: 0.42, w: 0.42, angle: 7)
    note(NSColor(srgbRed: 0.66, green: 0.85, blue: 1.0, alpha: 1), x: 0.60, y: 0.40, w: 0.40, angle: -5)
    note(NSColor(srgbRed: 1.0, green: 0.94, blue: 0.48, alpha: 1), x: 0.49, y: 0.56, w: 0.46, angle: -2.5)

    // Kritzel auf dem gelben Zettel
    ctx.saveGState()
    ctx.translateBy(x: s * 0.49, y: s * 0.56)
    ctx.rotate(by: -2.5 * .pi / 180)
    let ink = NSColor(srgbRed: 0.17, green: 0.17, blue: 0.2, alpha: 0.85)
    ink.setStroke()
    for (i, len) in [0.30, 0.24, 0.27].enumerated() {
        let y = s * (0.06 - CGFloat(i) * 0.075)
        let l = NSBezierPath()
        l.lineWidth = s * 0.016; l.lineCapStyle = .round
        l.move(to: NSPoint(x: -s * 0.16, y: y))
        l.curve(to: NSPoint(x: -s * 0.16 + s * len, y: y + s * 0.004),
                controlPoint1: NSPoint(x: -s * 0.08, y: y + s * 0.02), controlPoint2: NSPoint(x: s * 0.0, y: y - s * 0.018))
        l.stroke()
    }
    ctx.restoreGState()

    // Pinnnadel
    let pin = NSBezierPath(ovalIn: NSRect(x: s * 0.455, y: s * 0.72, width: s * 0.075, height: s * 0.075))
    ctx.setShadow(offset: CGSize(width: 0, height: -s * 0.008), blur: s * 0.012, color: NSColor.black.withAlphaComponent(0.4).cgColor)
    NSGradient(colors: [NSColor(srgbRed: 0.95, green: 0.35, blue: 0.3, alpha: 1),
                        NSColor(srgbRed: 0.72, green: 0.15, blue: 0.15, alpha: 1)])!.draw(in: pin, angle: -60)

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let root = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ".")
let set = root.appendingPathComponent("build/AppIcon.iconset")
try? FileManager.default.removeItem(at: set)
try! FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    try! render(base).write(to: set.appendingPathComponent("icon_\(base)x\(base).png"))
    try! render(base * 2).write(to: set.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
}
let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", set.path, "-o", root.appendingPathComponent("Resources/AppIcon.icns").path]
try! p.run(); p.waitUntilExit()
print("✓ Resources/AppIcon.icns")
