#!/usr/bin/env swift

import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let rgb = CGColorSpace(name: CGColorSpace.sRGB)!

func color(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: rgb, components: [
        CGFloat((hex >> 16) & 0xFF) / 255,
        CGFloat((hex >> 8) & 0xFF) / 255,
        CGFloat(hex & 0xFF) / 255,
        a,
    ])!
}

func drawIcon(into ctx: CGContext, pixels: Int) {
    let s = CGFloat(pixels) / 1024
    let small = pixels <= 32
    ctx.saveGState()
    ctx.scaleBy(x: s, y: s)
    ctx.setAllowsAntialiasing(true)
    ctx.interpolationQuality = .high

    let rect = CGRect(x: 100, y: 100, width: 824, height: 824)
    let squircle = CGPath(roundedRect: rect, cornerWidth: 185, cornerHeight: 185, transform: nil)

    if !small {
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -12 * s), blur: 22 * s, color: color(0x000000, 0.28))
        ctx.setFillColor(color(0x0E0F12))
        ctx.addPath(squircle)
        ctx.fillPath()
        ctx.restoreGState()
    }

    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.clip()

    let bg = CGGradient(colorsSpace: rgb,
                        colors: [color(0x2A2B30), color(0x0E0F12)] as CFArray,
                        locations: [0, 1])!
    ctx.drawLinearGradient(bg, start: CGPoint(x: 0, y: rect.maxY), end: CGPoint(x: 0, y: rect.minY), options: [])

    // Soft glow behind the check.
    let glow = CGGradient(colorsSpace: rgb,
                          colors: [color(0x5B8CFF, 0.35), color(0x5B8CFF, 0)] as CFArray,
                          locations: [0, 1])!
    let center = CGPoint(x: 512, y: 512)
    ctx.drawRadialGradient(glow, startCenter: center, startRadius: 0, endCenter: center, endRadius: 380, options: [])

    // Check: 380x290 box centered on the canvas (y-up coordinates).
    let w: CGFloat = 380, h: CGFloat = 290
    let box = CGRect(x: 512 - w / 2, y: 512 - h / 2, width: w, height: h)
    let check = CGMutablePath()
    check.move(to: CGPoint(x: box.minX, y: box.midY - 0.05 * h))
    check.addLine(to: CGPoint(x: box.minX + 0.36 * w, y: box.minY))
    check.addLine(to: CGPoint(x: box.maxX, y: box.maxY))
    let lineWidth: CGFloat = small ? 84 : 64
    let stroked = check.copy(strokingWithWidth: lineWidth, lineCap: .round, lineJoin: .round, miterLimit: 10)

    if !small {
        ctx.saveGState()
        ctx.setShadow(offset: .zero, blur: 40, color: color(0x5B8CFF, 0.8))
        ctx.setFillColor(color(0xA8C4FF))
        ctx.addPath(stroked)
        ctx.fillPath()
        ctx.restoreGState()
    }

    ctx.saveGState()
    ctx.addPath(stroked)
    ctx.clip()
    let cg = CGGradient(colorsSpace: rgb,
                        colors: [color(0xFFFFFF), color(0xA8C4FF)] as CFArray,
                        locations: [0, 1])!
    ctx.drawLinearGradient(cg, start: CGPoint(x: box.maxX, y: box.maxY), end: CGPoint(x: box.minX, y: box.minY), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    ctx.restoreGState()

    ctx.restoreGState()

    // Thin inner highlight border.
    if !small {
        ctx.saveGState()
        let inset = CGPath(roundedRect: rect.insetBy(dx: 1.5, dy: 1.5), cornerWidth: 183.5, cornerHeight: 183.5, transform: nil)
        ctx.setStrokeColor(color(0xFFFFFF, 0.18))
        ctx.setLineWidth(3)
        ctx.addPath(inset)
        ctx.strokePath()
        ctx.restoreGState()
    }

    ctx.restoreGState()
}

func renderPNG(pixels: Int) -> Data {
    let ctx = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                        space: rgb, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.clear(CGRect(x: 0, y: 0, width: pixels, height: pixels))
    drawIcon(into: ctx, pixels: pixels)
    let img = ctx.makeImage()!
    let data = NSMutableData()
    let dest = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, img, nil)
    CGImageDestinationFinalize(dest)
    return data as Data
}

let args = CommandLine.arguments
guard args.count >= 2 else {
    FileHandle.standardError.write(Data("usage: swift scripts/make-icon.swift <output.icns>\n".utf8))
    exit(1)
}
let output = URL(fileURLWithPath: args[1])
let fm = FileManager.default
try? fm.createDirectory(at: output.deletingLastPathComponent(), withIntermediateDirectories: true)

let iconset = fm.temporaryDirectory.appendingPathComponent("Taskr-\(UUID().uuidString).iconset")
try fm.createDirectory(at: iconset, withIntermediateDirectories: true)
defer { try? fm.removeItem(at: iconset) }

for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = scale == 1 ? "icon_\(base)x\(base).png" : "icon_\(base)x\(base)@2x.png"
        try renderPNG(pixels: base * scale).write(to: iconset.appendingPathComponent(name))
    }
}

let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", iconset.path, "-o", output.path]
try p.run()
p.waitUntilExit()
guard p.terminationStatus == 0 else {
    FileHandle.standardError.write(Data("iconutil failed (\(p.terminationStatus))\n".utf8))
    exit(1)
}
print("Generated \(output.path)")
