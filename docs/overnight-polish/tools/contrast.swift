// Measures text contrast in a region of a screenshot, as WCAG defines it: the background is the region's most common
// color (its median luminance) and the text is the pixel 3% from the end farthest from it (past the edge smoothing).
// usage: swift contrast.swift image.png x y w h   (pixels)        prints: text, background, ratio
import AppKit

let a = CommandLine.arguments
let image = NSImage(contentsOfFile: a[1])!
var rect = CGRect(x: 0, y: 0, width: image.size.width, height: image.size.height)
let cg = image.cgImage(forProposedRect: &rect, context: nil, hints: nil)!
let x = Int(a[2])!, y = Int(a[3])!, w = Int(a[4])!, h = Int(a[5])!
let region = cg.cropping(to: CGRect(x: x, y: y, width: w, height: h))!
let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.draw(region, in: CGRect(x: 0, y: 0, width: w, height: h))
let data = ctx.data!.bindMemory(to: UInt8.self, capacity: w * h * 4)

func channel(_ c: UInt8) -> Double {
    let s = Double(c) / 255
    return s <= 0.04045 ? s / 12.92 : pow((s + 0.055) / 1.055, 2.4)
}
var lum: [Double] = []
for i in 0..<(w * h) {
    let p = i * 4
    lum.append(0.2126 * channel(data[p]) + 0.7152 * channel(data[p + 1]) + 0.0722 * channel(data[p + 2]))
}
lum.sort()
let background = lum[lum.count / 2]
let dark = lum[Int(Double(lum.count) * 0.03)], light = lum[Int(Double(lum.count) * 0.97)]
let text = abs(dark - background) > abs(light - background) ? dark : light
let ratio = (max(text, background) + 0.05) / (min(text, background) + 0.05)
print(String(format: "text %.3f  background %.3f  contrast %.1f:1", text, background, ratio))
