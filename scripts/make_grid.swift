import CoreGraphics
import CoreImage
import ImageIO
import Foundation

guard CommandLine.arguments.count >= 3 else {
    fputs("Usage: swift make_grid.swift <input_image> <output_grid_jpg>\n", stderr)
    exit(1)
}

let inURL = URL(fileURLWithPath: CommandLine.arguments[1])
let outURL = URL(fileURLWithPath: CommandLine.arguments[2])

// Same 3:4 center crop as retouch_watch.swift, so the coordinates match.
guard let photo = CIImage(contentsOf: inURL, options: [.applyOrientationProperty: true]) else {
    fputs("Failed to load image: \(inURL.path)\n", stderr)
    exit(1)
}
let size = CGSize(width: 1200, height: 1600)
let fill = max(size.width / photo.extent.width, size.height / photo.extent.height)
let fitted = photo
    .transformed(by: CGAffineTransform(translationX: -photo.extent.minX, y: -photo.extent.minY))
    .transformed(by: CGAffineTransform(scaleX: fill, y: fill))
    .transformed(by: CGAffineTransform(translationX: (size.width - photo.extent.width * fill) / 2,
                                       y: (size.height - photo.extent.height * fill) / 2))
guard let img = CIContext().createCGImage(fitted, from: CGRect(origin: .zero, size: size)) else {
    fputs("Failed to render image\n", stderr)
    exit(1)
}

let w = img.width, h = img.height
let cs = CGColorSpaceCreateDeviceRGB()
let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))

// Cyan lines every 0.1
ctx.setStrokeColor(red: 0, green: 1, blue: 1, alpha: 0.55)
ctx.setLineWidth(1.5)
for i in 1..<10 {
    let x = CGFloat(w) * CGFloat(i) / 10.0
    let y = CGFloat(h) * CGFloat(i) / 10.0
    ctx.move(to: CGPoint(x: x, y: 0)); ctx.addLine(to: CGPoint(x: x, y: CGFloat(h)))
    ctx.move(to: CGPoint(x: 0, y: y)); ctx.addLine(to: CGPoint(x: CGFloat(w), y: y))
}
ctx.strokePath()

// Faint yellow lines every 0.05
ctx.setStrokeColor(red: 1, green: 1, blue: 0, alpha: 0.25)
ctx.setLineWidth(0.8)
for i in 1..<20 where i % 2 == 1 {
    let x = CGFloat(w) * CGFloat(i) / 20.0
    let y = CGFloat(h) * CGFloat(i) / 20.0
    ctx.move(to: CGPoint(x: x, y: 0)); ctx.addLine(to: CGPoint(x: x, y: CGFloat(h)))
    ctx.move(to: CGPoint(x: 0, y: y)); ctx.addLine(to: CGPoint(x: CGFloat(w), y: y))
}
ctx.strokePath()

let out = ctx.makeImage()!
let dest = CGImageDestinationCreateWithURL(outURL as CFURL, "public.jpeg" as CFString, 1, nil)!
CGImageDestinationAddImage(dest, out, [kCGImageDestinationLossyCompressionQuality: 0.88] as CFDictionary)
guard CGImageDestinationFinalize(dest) else {
    fputs("Could not write \(outURL.path)\n", stderr)
    exit(1)
}
print("Grid saved: \(outURL.path) (\(w)x\(h))")
