import AppKit
func load(_ p: String) -> NSBitmapImageRep { NSBitmapImageRep(data: try! Data(contentsOf: URL(fileURLWithPath: p)))! }
func rgb(_ r: NSBitmapImageRep, _ x: Double, _ y: Double) -> (Double, Double, Double) {
    let c = r.colorAt(x: Int(x * Double(r.pixelsWide)), y: Int(y * Double(r.pixelsHigh)))!.usingColorSpace(.sRGB)!
    return (c.redComponent, c.greenComponent, c.blueComponent)
}
func luma(_ c: (Double, Double, Double)) -> Double { (c.0 + c.1 + c.2) / 3 }
func check(_ ok: Bool, _ name: String) { print(ok ? "PASS" : "FAIL", name); if !ok { exit(1) } }
let grid = load(CommandLine.arguments[1]), dir = CommandLine.arguments[2]
let full = load(dir + "/full.jpg"), focused = load(dir + "/focused.jpg")
for (n, r) in [("full", full), ("focused", focused)] {
    check(r.pixelsWide == 2160 && r.pixelsHigh == 2880, "\(n) is 2160x2880")
}
check(grid.pixelsWide == 1200 && grid.pixelsHigh == 1600, "grid uses the same 3:4 frame")
check(luma(rgb(full, 0.06, 0.93)) < luma(rgb(grid, 0.06, 0.93)) - 0.05, "background is darker")
check(luma(rgb(full, 0.36, 0.60)) < luma(rgb(grid, 0.36, 0.60)), "screen black is deeper")
let a = rgb(grid, 0.53, 0.43), b = rgb(full, 0.53, 0.43)
check(b.0 - b.2 > a.0 - a.2, "icon is more saturated")
// Two points on the clutter that remain inside the focused crop (which ends at x=0.88). The crop maps x to (x-0.12)/0.76, y likewise.
for x in [0.877, 0.871] {
    let before = luma(rgb(grid, x, 0.15)), after = luma(rgb(focused, (x - 0.12) / 0.76, 0.03 / 0.76))
    check(before > 0.95 && after < 0.45, "clutter is gone at x=\(x)")
}
