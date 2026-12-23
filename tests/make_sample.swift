// Draws a synthetic "watch on a desk" photo, so tests need no personal picture.
import AppKit
let size = CGSize(width: 1600, height: 1600) // square on purpose: exercises the center crop
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1600, pixelsHigh: 1600, bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                           bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
func fill(_ color: NSColor, _ rect: CGRect, _ radius: CGFloat = 0) {
    color.setFill(); NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
}
fill(NSColor(red: 0.62, green: 0.48, blue: 0.35, alpha: 1), CGRect(origin: .zero, size: size))
for i in 0..<20 { fill(NSColor(white: 0, alpha: 0.05), CGRect(x: 0, y: i * 80, width: 1600, height: 24)) }
fill(NSColor(white: 0.25, alpha: 1), CGRect(x: 690, y: 0, width: 220, height: 1600))
fill(NSColor(white: 0.55, alpha: 1), CGRect(x: 570, y: 520, width: 460, height: 560), 110)
fill(NSColor(white: 0.10, alpha: 1), CGRect(x: 595, y: 545, width: 410, height: 510), 90)
NSColor(red: 0.85, green: 0.35, blue: 0.40, alpha: 1).setFill()
NSBezierPath(ovalIn: CGRect(x: 740, y: 850, width: 120, height: 120)).fill()
func text(_ value: String, _ y: CGFloat, _ points: CGFloat) {
    let a: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: points, weight: .semibold),
                                            .foregroundColor: NSColor(white: 0.85, alpha: 1)]
    let w = value.size(withAttributes: a).width
    value.draw(at: CGPoint(x: 800 - w / 2, y: y), withAttributes: a)
}
text("10:09", 700, 110); text("Tap to start", 630, 42)
fill(.white, CGRect(x: 1240, y: 1330, width: 60, height: 60), 30) // desk clutter to patch out
try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
