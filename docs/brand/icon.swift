// Draws the Dart Dine logo from the shapes in "Dart Dine logo - app icon.svg", with the fork and knife bigger and
// the pin's head wider to hold them. usage: swift icon.swift <utensilScale> <headRadius> <out-dir>
// Writes icon-1024.png (opaque, green background) and mark.png (white on transparent, green parts cut out).
import AppKit

let args = CommandLine.arguments
let k = CGFloat(Double(args[1])!)          // fork-and-knife scale (1 = the original)
let r = CGFloat(Double(args[2])!)          // pin head radius (196 in the original)
let out = args[3]
let green = CGColor(srgbRed: 0, green: 0x69/255.0, blue: 0x3E/255.0, alpha: 1)
let white = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)

let tip = CGPoint(x: 512, y: 800)
// The head moves up as it grows, so the top keeps its margin and the tip stays on the plate.
let cy: CGFloat = 402 - (r - 196) * 0.6
// A little lower in the head as they grow, so the tines keep room under the top of the curve.
let utensilCenterY: CGFloat = cy + 34 + (k - 1) * 48

func pinPath() -> CGPath {
    let p = CGMutablePath()
    let drop = tip.y - cy
    p.move(to: tip)
    p.addCurve(to: CGPoint(x: 512 - r, y: cy), control1: CGPoint(x: 512 - 0.55 * r, y: cy + 0.58 * drop),
               control2: CGPoint(x: 512 - r, y: cy + 0.305 * drop))
    p.addArc(center: CGPoint(x: 512, y: cy), radius: r, startAngle: .pi, endAngle: 0, clockwise: false)
    p.addCurve(to: tip, control1: CGPoint(x: 512 + r, y: cy + 0.305 * drop), control2: CGPoint(x: 512 + 0.55 * r, y: cy + 0.58 * drop))
    p.closeSubpath()
    return p
}

/// The fork and knife, from the SVG's groups (fork at 474, knife at 570, both at y 436), scaled about their middle.
func utensils(_ ctx: CGContext) {
    ctx.saveGState()
    ctx.translateBy(x: 512, y: utensilCenterY)
    ctx.scaleBy(x: k, y: k)
    ctx.translateBy(x: -512, y: -436)
    func round(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ rad: CGFloat) {
        ctx.addPath(CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: rad, cornerHeight: rad, transform: nil))
    }
    // Fork
    ctx.saveGState(); ctx.translateBy(x: 474, y: 436)
    round(-43, -150, 22, 96, 11); round(-11, -150, 22, 96, 11); round(21, -150, 22, 96, 11)
    let neck = CGMutablePath()
    neck.move(to: CGPoint(x: -43, y: -74)); neck.addLine(to: CGPoint(x: 43, y: -74)); neck.addLine(to: CGPoint(x: 43, y: -54))
    neck.addCurve(to: CGPoint(x: 0, y: 0), control1: CGPoint(x: 43, y: -12), control2: CGPoint(x: 20, y: 0))
    neck.addCurve(to: CGPoint(x: -43, y: -54), control1: CGPoint(x: -20, y: 0), control2: CGPoint(x: -43, y: -12))
    neck.closeSubpath()
    ctx.addPath(neck)
    round(-17, -20, 34, 170, 17)
    ctx.restoreGState()
    // Knife
    ctx.saveGState(); ctx.translateBy(x: 570, y: 436)
    let blade = CGMutablePath()
    blade.move(to: CGPoint(x: -21, y: 20)); blade.addLine(to: CGPoint(x: -21, y: -112))
    blade.addCurve(to: CGPoint(x: 6, y: -150), control1: CGPoint(x: -21, y: -138), control2: CGPoint(x: -4, y: -150))
    blade.addCurve(to: CGPoint(x: 23, y: -78), control1: CGPoint(x: 19, y: -147), control2: CGPoint(x: 23, y: -118))
    blade.addLine(to: CGPoint(x: 23, y: 20)); blade.closeSubpath()
    ctx.addPath(blade)
    round(-17, 10, 34, 140, 17)
    ctx.restoreGState()
    ctx.restoreGState()
}

/// Draws the logo. `cut` is the color of the green details: green on the icon, clear (cut out) on the mark.
func draw(_ ctx: CGContext, background: Bool) {
    // SVG coordinates (y down).
    ctx.translateBy(x: 0, y: 1024); ctx.scaleBy(x: 1, y: -1)
    if background { ctx.setFillColor(green); ctx.fill(CGRect(x: 0, y: 0, width: 1024, height: 1024)) }
    func cutting(_ body: () -> Void) {
        if background { ctx.setFillColor(green); ctx.setStrokeColor(green); body() }
        else { ctx.saveGState(); ctx.setBlendMode(.clear); body(); ctx.restoreGState() }
    }
    // The plate, and its rim.
    ctx.setFillColor(white)
    ctx.fillEllipse(in: CGRect(x: 512 - 330, y: 800 - 84, width: 660, height: 168))
    cutting {
        ctx.setLineWidth(10)
        ctx.strokeEllipse(in: CGRect(x: 512 - 247.5, y: 800 - 55.44, width: 495, height: 110.88))
    }
    // The pin, with a green edge where it stands on the plate.
    cutting {
        ctx.addPath(pinPath()); ctx.setLineWidth(14); ctx.setLineJoin(.round); ctx.strokePath()
    }
    ctx.setFillColor(white); ctx.addPath(pinPath()); ctx.fillPath()
    cutting { utensils(ctx); ctx.fillPath() }
}

func write(_ image: CGImage, _ name: String) {
    let rep = NSBitmapImageRep(cgImage: image)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out + "/" + name))
}

let rgb = CGColorSpace(name: CGColorSpace.sRGB)!
// The icon: opaque, as the App Store asks.
let icon = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0, space: rgb,
                     bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
draw(icon, background: true)
write(icon.makeImage()!, "icon-1024.png")
// The mark: white on transparent, cropped to the drawing with a little room, at 2x of the SVG.
let mark = CGContext(data: nil, width: 1024 * 2, height: 1024 * 2, bitsPerComponent: 8, bytesPerRow: 0, space: rgb,
                     bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
mark.scaleBy(x: 2, y: 2)
draw(mark, background: false)
let top = cy - r - 10
let crop = CGRect(x: (172) * 2, y: top * 2, width: 680 * 2, height: (894 - top) * 2)
write(mark.makeImage()!.cropping(to: crop)!, "mark.png")
print("head center y \(cy), utensils center y \(utensilCenterY), mark crop \(crop)")
