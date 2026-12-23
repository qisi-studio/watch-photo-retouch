import CoreImage
import CoreGraphics
import ImageIO
import Foundation

struct EllipseSpec: Decodable {
    let x: CGFloat
    let y_top: CGFloat
    let w: CGFloat
    let h: CGFloat
    let alpha: CGFloat?
}

struct PatchSpec: Decodable {
    let dx: CGFloat
    let dy_top: CGFloat
    let ev: CGFloat?
    let blur: CGFloat?
    let mask_feather: CGFloat?
    let ellipses: [EllipseSpec]
}

struct WatchMaskSpec: Decodable {
    let cx: CGFloat
    let cy_top: CGFloat
    let w: CGFloat
    let h: CGFloat
    let angle_deg: CGFloat
    let corner_radius: CGFloat
    let feather: CGFloat
    let saturation: CGFloat
    let vibrance: CGFloat
    let contrast: CGFloat
    let sharp_radius: CGFloat
    let sharp_intensity: CGFloat
}

struct IconBoostSpec: Decodable {
    let enabled: Bool
    let cx: CGFloat
    let cy_top: CGFloat
    let r: CGFloat
    let feather: CGFloat
    let saturation: CGFloat
    let vibrance: CGFloat
}

struct SecondaryBoostSpec: Decodable {
    let enabled: Bool
    let x: CGFloat
    let y_top: CGFloat
    let w: CGFloat
    let h: CGFloat
    let alpha: CGFloat
    let ev: CGFloat
    let saturation: CGFloat
    let contrast: CGFloat
}

struct CropSpec: Decodable {
    let x: CGFloat
    let y_top: CGFloat
    let scale: CGFloat
    let vignette_cx: CGFloat
    let vignette_cy_top: CGFloat
    let vignette_intensity: CGFloat
}

struct RetouchConfig: Decodable {
    let work_width: CGFloat
    let work_height: CGFloat
    let bg_ev: CGFloat
    let bg_saturation: CGFloat
    let bg_blur: CGFloat
    let focus_feather: CGFloat
    let focus_ellipses: [EllipseSpec]
    let patches: [PatchSpec]?
    let watch_mask: WatchMaskSpec
    let icon_boost: IconBoostSpec?
    let secondary_boost: SecondaryBoostSpec?
    let crop: CropSpec
}

guard CommandLine.arguments.count >= 4 else {
    fputs("Usage: retouch_watch <input_image> <config.json> <output_dir>\n", stderr)
    exit(1)
}

let inPath = CommandLine.arguments[1]
let cfgPath = CommandLine.arguments[2]
let outDir = CommandLine.arguments[3]

let cfgData = try Data(contentsOf: URL(fileURLWithPath: cfgPath))
let cfg = try JSONDecoder().decode(RetouchConfig.self, from: cfgData)

guard let fullCI = CIImage(contentsOf: URL(fileURLWithPath: inPath),
                           options: [.applyOrientationProperty: true]) else {
    fputs("Failed to load input image: \(inPath)\n", stderr); exit(1)
}

let ctx = CIContext(options: [.workingColorSpace: CGColorSpace(name: CGColorSpace.extendedSRGB)!])
let workW = cfg.work_width
let workH = cfg.work_height
let workSize = CGSize(width: workW, height: workH)
let previewSize = CGSize(width: 1080, height: (1080 * workH / workW).rounded())
let fullRect = CGRect(origin: .zero, size: workSize)

// Scale to fill, then center-crop. Never stretch a photo with another aspect ratio.
let source = fullCI.transformed(by: CGAffineTransform(translationX: -fullCI.extent.minX, y: -fullCI.extent.minY))
let fill = max(workW / source.extent.width, workH / source.extent.height)
let baseFull = source
    .transformed(by: CGAffineTransform(scaleX: fill, y: fill))
    .transformed(by: CGAffineTransform(translationX: (workW - source.extent.width * fill) / 2,
                                       y: (workH - source.extent.height * fill) / 2))
    .cropped(to: fullRect)

func ciRect(x: CGFloat, yTop: CGFloat, w: CGFloat, h: CGFloat) -> CGRect {
    let yCI = (1.0 - yTop - h) * workH
    return CGRect(x: x * workW, y: yCI, width: w * workW, height: h * workH)
}

func makeMask(draw: (CGContext) -> Void) -> CIImage {
    let cs = CGColorSpaceCreateDeviceGray()
    let c = CGContext(data: nil, width: Int(workW), height: Int(workH),
                      bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                      bitmapInfo: CGImageAlphaInfo.none.rawValue)!
    c.setFillColor(gray: 0, alpha: 1)
    c.fill(fullRect)
    draw(c)
    return CIImage(cgImage: c.makeImage()!)
}

func applyPatches(to img: CIImage) -> CIImage {
    guard let patches = cfg.patches, !patches.isEmpty else { return img }
    var out = img
    for p in patches {
        var patchImg = out.transformed(by: CGAffineTransform(translationX: p.dx * workW, y: -p.dy_top * workH))
        if let ev = p.ev {
            patchImg = patchImg.applyingFilter("CIExposureAdjust", parameters: [kCIInputEVKey: ev])
        }
        if let blur = p.blur, blur > 0 {
            patchImg = patchImg.clampedToExtent()
                .applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: blur])
        }
        patchImg = patchImg.cropped(to: fullRect)

        let mask = makeMask { c in
            c.setFillColor(gray: 1, alpha: 1)
            for e in p.ellipses {
                c.fillEllipse(in: ciRect(x: e.x, yTop: e.y_top, w: e.w, h: e.h))
            }
        }.applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: p.mask_feather ?? 16.0])
         .cropped(to: fullRect)

        out = patchImg.applyingFilter("CIBlendWithMask", parameters: [
            kCIInputBackgroundImageKey: out,
            kCIInputMaskImageKey: mask
        ])
    }
    return out
}

func applyGrade(to source: CIImage) -> CIImage {
    let subjectLayer = source
        .applyingFilter("CIExposureAdjust", parameters: [kCIInputEVKey: 0.05])
        .applyingFilter("CIColorControls", parameters: [
            kCIInputSaturationKey: 0.90,
            kCIInputContrastKey: 1.05
        ])

    let bgLayer = source
        .applyingFilter("CIExposureAdjust", parameters: [kCIInputEVKey: cfg.bg_ev])
        .applyingFilter("CIColorControls", parameters: [
            kCIInputSaturationKey: cfg.bg_saturation,
            kCIInputContrastKey: 1.05
        ])
        .clampedToExtent()
        .applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: cfg.bg_blur])
        .cropped(to: fullRect)

    let focusMask = makeMask { c in
        for e in cfg.focus_ellipses {
            c.setFillColor(gray: e.alpha ?? 1.0, alpha: 1.0)
            c.fillEllipse(in: ciRect(x: e.x, yTop: e.y_top, w: e.w, h: e.h))
        }
    }.applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: cfg.focus_feather])
     .cropped(to: fullRect)

    var comp = subjectLayer.applyingFilter("CIBlendWithMask", parameters: [
        kCIInputBackgroundImageKey: bgLayer,
        kCIInputMaskImageKey: focusMask
    ])

    let wm = cfg.watch_mask
    let watchMask = makeMask { c in
        c.saveGState()
        let cx = wm.cx * workW
        let cy = (1.0 - wm.cy_top) * workH
        c.translateBy(x: cx, y: cy)
        c.rotate(by: wm.angle_deg * .pi / 180.0)
        let rw = wm.w * workW
        let rh = wm.h * workH
        let rect = CGRect(x: -rw / 2, y: -rh / 2, width: rw, height: rh)
        let cr = wm.corner_radius * workW
        c.addPath(CGPath(roundedRect: rect, cornerWidth: cr, cornerHeight: cr, transform: nil))
        c.setFillColor(gray: 1.0, alpha: 1.0)
        c.fillPath()
        c.restoreGState()
    }.applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: wm.feather])
     .cropped(to: fullRect)

    let watchEnhanced = source
        .applyingFilter("CIToneCurve", parameters: [
            "inputPoint0": CIVector(x: 0.0, y: 0.0),
            "inputPoint1": CIVector(x: 0.15, y: 0.06),
            "inputPoint2": CIVector(x: 0.48, y: 0.50),
            "inputPoint3": CIVector(x: 0.80, y: 0.87),
            "inputPoint4": CIVector(x: 1.0, y: 1.0)
        ])
        .applyingFilter("CIVibrance", parameters: ["inputAmount": wm.vibrance])
        .applyingFilter("CIColorControls", parameters: [
            kCIInputSaturationKey: wm.saturation,
            kCIInputContrastKey: wm.contrast,
            kCIInputBrightnessKey: 0.01
        ])
        .applyingFilter("CIUnsharpMask", parameters: [
            kCIInputRadiusKey: wm.sharp_radius,
            kCIInputIntensityKey: wm.sharp_intensity
        ])

    comp = watchEnhanced.applyingFilter("CIBlendWithMask", parameters: [
        kCIInputBackgroundImageKey: comp,
        kCIInputMaskImageKey: watchMask
    ])

    if let icon = cfg.icon_boost, icon.enabled {
        let iconMask = makeMask { c in
            let fx = icon.cx * workW
            let fy = (1.0 - icon.cy_top) * workH
            let r = icon.r * workW
            c.setFillColor(gray: 1.0, alpha: 1.0)
            c.fillEllipse(in: CGRect(x: fx - r, y: fy - r, width: 2 * r, height: 2 * r))
        }.applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: icon.feather])
         .cropped(to: fullRect)

        let iconPop = comp
            .applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: icon.saturation, kCIInputContrastKey: 1.05])
            .applyingFilter("CIVibrance", parameters: ["inputAmount": icon.vibrance])

        comp = iconPop.applyingFilter("CIBlendWithMask", parameters: [
            kCIInputBackgroundImageKey: comp,
            kCIInputMaskImageKey: iconMask
        ])
    }

    if let sec = cfg.secondary_boost, sec.enabled {
        let secMask = makeMask { c in
            c.setFillColor(gray: sec.alpha, alpha: 1.0)
            c.fillEllipse(in: ciRect(x: sec.x, yTop: sec.y_top, w: sec.w, h: sec.h))
        }.applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: 40.0])
         .cropped(to: fullRect)

        let secPop = comp
            .applyingFilter("CIExposureAdjust", parameters: [kCIInputEVKey: sec.ev])
            .applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: sec.saturation, kCIInputContrastKey: sec.contrast])
            .applyingFilter("CIUnsharpMask", parameters: [kCIInputRadiusKey: 1.6, kCIInputIntensityKey: 0.35])

        comp = secPop.applyingFilter("CIBlendWithMask", parameters: [
            kCIInputBackgroundImageKey: comp,
            kCIInputMaskImageKey: secMask
        ])
    }
    return comp
}

func saveJPEG(_ image: CIImage, extent: CGRect, outSize: CGSize, to path: String) {
    let cropped = image.cropped(to: extent)
    let scaled = cropped
        .transformed(by: CGAffineTransform(translationX: -extent.origin.x, y: -extent.origin.y))
        .transformed(by: CGAffineTransform(scaleX: outSize.width / extent.width, y: outSize.height / extent.height))
    guard let cg = ctx.createCGImage(scaled, from: CGRect(origin: .zero, size: outSize),
                                     format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!) else {
        fputs("Render failed for \(path)\n", stderr); exit(1)
    }
    let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, "public.jpeg" as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, cg, [kCGImageDestinationLossyCompressionQuality: 0.94] as CFDictionary)
    guard CGImageDestinationFinalize(dest) else {
        fputs("Could not write \(path)\n", stderr); exit(1)
    }
    print("Saved \(path) (\(Int(outSize.width))x\(Int(outSize.height)))")
}

try FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)

let cleaned = applyPatches(to: baseFull)
let gradedClean = applyGrade(to: cleaned)

let cropRect = ciRect(x: cfg.crop.x, yTop: cfg.crop.y_top, w: cfg.crop.scale, h: cfg.crop.scale)
let vigFocused = gradedClean.cropped(to: cropRect)
    .applyingFilter("CIVignetteEffect", parameters: [
        kCIInputCenterKey: CIVector(x: cropRect.origin.x + cfg.crop.vignette_cx * cropRect.width,
                                    y: cropRect.origin.y + (1.0 - cfg.crop.vignette_cy_top) * cropRect.height),
        kCIInputRadiusKey: cropRect.width * 0.78,
        kCIInputIntensityKey: cfg.crop.vignette_intensity,
        "inputFalloff": 0.72
    ])

saveJPEG(vigFocused, extent: cropRect, outSize: workSize, to: "\(outDir)/focused.jpg")
saveJPEG(vigFocused, extent: cropRect, outSize: previewSize, to: "\(outDir)/preview_focused.jpg")

let gradedFull = applyGrade(to: baseFull)
    .applyingFilter("CIVignetteEffect", parameters: [
        kCIInputCenterKey: CIVector(x: 0.30 * workW, y: 0.42 * workH),
        kCIInputRadiusKey: workW * 0.72,
        kCIInputIntensityKey: cfg.crop.vignette_intensity + 0.06,
        "inputFalloff": 0.70
    ])

saveJPEG(gradedFull, extent: fullRect, outSize: workSize, to: "\(outDir)/full.jpg")
saveJPEG(gradedFull, extent: fullRect, outSize: previewSize, to: "\(outDir)/preview_full.jpg")
