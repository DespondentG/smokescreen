// Draws the SmokeScreen app icon: a glowing phone screen veiled by drifting smoke.
// Usage: swift assets/make-icon.swift assets/icon.png
import AppKit

let S: CGFloat = 1024
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon.png"
let cs = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: Int(S), height: Int(S), bitsPerComponent: 8, bytesPerRow: 0,
                    space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
  CGColor(srgbRed: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255,
          blue: CGFloat(hex & 255) / 255, alpha: a)
}
func grad(_ colors: [CGColor], _ locs: [CGFloat]) -> CGGradient {
  CGGradient(colorsSpace: cs, colors: colors as CFArray, locations: locs)!
}

// --- Background tile (macOS icon grid: 824pt square, ~185pt corners) ---
let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
let tilePath = CGPath(roundedRect: tile, cornerWidth: 185, cornerHeight: 185, transform: nil)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: rgb(0x000000, 0.45))
ctx.addPath(tilePath); ctx.setFillColor(rgb(0x0E1020)); ctx.fillPath()
ctx.restoreGState()

ctx.saveGState()
ctx.addPath(tilePath); ctx.clip()
ctx.drawLinearGradient(grad([rgb(0x262B52), rgb(0x12142A), rgb(0x090A14)], [0, 0.55, 1]),
                       start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])
// soft violet glow behind the phone
ctx.drawRadialGradient(grad([rgb(0x7C5CFF, 0.55), rgb(0x7C5CFF, 0)], [0, 1]),
                       startCenter: CGPoint(x: 512, y: 560), startRadius: 0,
                       endCenter: CGPoint(x: 512, y: 560), endRadius: 420, options: [])

// --- Phone ---
let phone = CGRect(x: 512 - 175, y: 230, width: 350, height: 610)
let phonePath = CGPath(roundedRect: phone, cornerWidth: 68, cornerHeight: 68, transform: nil)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 40, color: rgb(0x000000, 0.6))
ctx.addPath(phonePath); ctx.setFillColor(rgb(0x0B0C16)); ctx.fillPath()
ctx.restoreGState()
// bezel highlight
ctx.addPath(phonePath); ctx.setLineWidth(6)
ctx.replacePathWithStrokedPath(); ctx.saveGState(); ctx.clip()
ctx.drawLinearGradient(grad([rgb(0xB9B4FF, 0.9), rgb(0x3A3D63, 0.6)], [0, 1]),
                       start: CGPoint(x: phone.minX, y: phone.maxY), end: CGPoint(x: phone.maxX, y: phone.minY), options: [])
ctx.restoreGState()

// glowing screen
let screen = phone.insetBy(dx: 22, dy: 22)
let screenPath = CGPath(roundedRect: screen, cornerWidth: 48, cornerHeight: 48, transform: nil)
ctx.saveGState()
ctx.addPath(screenPath); ctx.clip()
ctx.drawLinearGradient(grad([rgb(0x4FE3D0), rgb(0x5A8CFF), rgb(0x8B5CFF)], [0, 0.5, 1]),
                       start: CGPoint(x: screen.minX, y: screen.maxY), end: CGPoint(x: screen.maxX, y: screen.minY), options: [])
// sheen
ctx.drawLinearGradient(grad([rgb(0xFFFFFF, 0.28), rgb(0xFFFFFF, 0)], [0, 1]),
                       start: CGPoint(x: screen.minX, y: screen.maxY), end: CGPoint(x: screen.midX, y: screen.midY), options: [])
// camera dot
ctx.setFillColor(rgb(0x0B0C16, 0.85))
ctx.fillEllipse(in: CGRect(x: screen.midX - 11, y: screen.maxY - 42, width: 22, height: 22))
ctx.restoreGState()

// Smoke rises from the bottom, swaying and thinning as it climbs.
// Each plume is drawn as many short segments whose width and opacity fade with height.
func plume(x0: CGFloat, y0: CGFloat, height: CGFloat, sway: CGFloat, freq: CGFloat,
           phase: CGFloat, drift: CGFloat, w0: CGFloat, a0: CGFloat, blur: CGFloat) {
  let n = 260
  var prev = CGPoint(x: x0, y: y0)
  for k in 1...n {
    let t = CGFloat(k) / CGFloat(n)
    let x = x0 + drift * t + sway * t * sin(phase + freq * t * .pi * 2)
    let y = y0 + height * t
    let p = CGPoint(x: x, y: y)
    let fade = sin(.pi * min(1, t * 1.15))          // soft start, soft end
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: blur * (0.6 + t), color: rgb(0xDDE3FF, a0 * fade))
    ctx.setLineCap(.butt)
    ctx.setLineWidth(w0 * (1 - 0.65 * t))
    ctx.setStrokeColor(rgb(0xF4F6FF, a0 * fade))
    ctx.move(to: prev); ctx.addLine(to: p); ctx.strokePath()
    ctx.restoreGState()
    prev = p
  }
}
// wide hazy body
plume(x0: 330, y0: 120, height: 640, sway: 120, freq: 0.9, phase: 0.0, drift: 220, w0: 170, a0: 0.10, blur: 70)
plume(x0: 640, y0: 110, height: 600, sway: 110, freq: 0.8, phase: 2.2, drift: -200, w0: 160, a0: 0.10, blur: 70)
// mid wisps
plume(x0: 400, y0: 140, height: 640, sway: 90, freq: 1.2, phase: 0.6, drift: 170, w0: 70, a0: 0.18, blur: 34)
plume(x0: 600, y0: 130, height: 620, sway: 80, freq: 1.3, phase: 2.8, drift: -150, w0: 64, a0: 0.18, blur: 32)
// fine curling strands
plume(x0: 450, y0: 160, height: 600, sway: 70, freq: 1.7, phase: 1.1, drift: 120, w0: 18, a0: 0.62, blur: 14)
plume(x0: 560, y0: 150, height: 590, sway: 75, freq: 1.6, phase: 3.6, drift: -110, w0: 16, a0: 0.58, blur: 14)
plume(x0: 500, y0: 140, height: 520, sway: 55, freq: 2.1, phase: 5.0, drift: 30, w0: 12, a0: 0.5, blur: 12)
ctx.restoreGState()

let img = ctx.makeImage()!
let rep = NSBitmapImageRep(cgImage: img)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("wrote \(out)")
