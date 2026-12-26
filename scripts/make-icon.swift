// Draws the app icon and writes it as an .iconset folder, ready for `iconutil`.
//
//     swift scripts/make-icon.swift build/AppIcon.iconset
//     iconutil -c icns build/AppIcon.iconset -o build/AppIcon.icns

import AppKit
import CoreGraphics

/// Draws the icon into a square context `size` pixels on a side.
func drawIcon(in context: CGContext, size: CGFloat) {
    // Work in the 1024-point grid Apple's icon template uses, whatever the output size.
    context.scaleBy(x: size / 1024, y: size / 1024)
    let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
    func color(_ hex: UInt32, alpha: CGFloat = 1) -> CGColor {
        CGColor(
            colorSpace: colorSpace,
            components: [
                CGFloat((hex >> 16) & 0xFF) / 255, CGFloat((hex >> 8) & 0xFF) / 255,
                CGFloat(hex & 0xFF) / 255, alpha,
            ])!
    }
    func gradient(_ top: UInt32, _ bottom: UInt32, in rect: CGRect) {
        let gradient = CGGradient(
            colorsSpace: colorSpace, colors: [color(top), color(bottom)] as CFArray, locations: [0, 1])!
        context.drawLinearGradient(
            gradient, start: CGPoint(x: rect.midX, y: rect.maxY),
            end: CGPoint(x: rect.midX, y: rect.minY), options: [])
    }

    // The standard macOS icon body: an 824-point rounded square with a soft shadow beneath.
    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    let bodyPath = CGPath(roundedRect: body, cornerWidth: 186, cornerHeight: 186, transform: nil)

    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: color(0x000000, alpha: 0.3))
    context.addPath(bodyPath)
    context.setFillColor(color(0x23262B))
    context.fillPath()
    context.restoreGState()

    context.saveGState()
    context.addPath(bodyPath)
    context.clip()
    gradient(0x3A3E46, 0x17191D, in: body)

    // The trackpad.
    let pad = CGRect(x: 196, y: 262, width: 632, height: 500)
    let padPath = CGPath(roundedRect: pad, cornerWidth: 68, cornerHeight: 68, transform: nil)
    context.saveGState()
    context.addPath(padPath)
    context.clip()
    gradient(0x2A2E35, 0x22252B, in: pad)
    context.restoreGState()
    context.addPath(padPath)
    context.setStrokeColor(color(0xFFFFFF, alpha: 0.22))
    context.setLineWidth(8)
    context.strokePath()

    // One glowing strip along each edge.
    let edges: [(CGPoint, CGPoint, UInt32)] = [
        (CGPoint(x: pad.maxX - 38, y: pad.minY + 104), CGPoint(x: pad.maxX - 38, y: pad.maxY - 104), 0x34D6C8),
        (CGPoint(x: pad.minX + 38, y: pad.minY + 104), CGPoint(x: pad.minX + 38, y: pad.maxY - 104), 0xFFC247),
        (CGPoint(x: pad.minX + 116, y: pad.maxY - 38), CGPoint(x: pad.maxX - 116, y: pad.maxY - 38), 0xFF7A3D),
        (CGPoint(x: pad.minX + 116, y: pad.minY + 38), CGPoint(x: pad.maxX - 116, y: pad.minY + 38), 0x5BD96A),
    ]
    context.setLineCap(.round)
    context.setLineWidth(30)
    for (start, end, hex) in edges {
        context.saveGState()
        // Shadow blur is measured in pixels, so it has to follow the output size.
        context.setShadow(offset: .zero, blur: 44 * size / 1024, color: color(hex, alpha: 0.95))
        context.setStrokeColor(color(hex))
        context.move(to: start)
        context.addLine(to: end)
        context.strokePath()
        context.restoreGState()
    }

    // A shape drawn in the middle.
    context.move(to: CGPoint(x: 352, y: 468))
    context.addCurve(
        to: CGPoint(x: 470, y: 548), control1: CGPoint(x: 374, y: 580), control2: CGPoint(x: 438, y: 622))
    context.addCurve(
        to: CGPoint(x: 560, y: 478), control1: CGPoint(x: 502, y: 474), control2: CGPoint(x: 518, y: 420))
    context.addCurve(
        to: CGPoint(x: 674, y: 560), control1: CGPoint(x: 600, y: 534), control2: CGPoint(x: 614, y: 596))
    context.setStrokeColor(color(0xFFFFFF))
    context.setLineWidth(30)
    context.setLineJoin(.round)
    context.strokePath()
    context.restoreGState()
}

func png(size: Int) -> Data {
    let context = CGContext(
        data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    drawIcon(in: context, size: CGFloat(size))
    let bitmap = NSBitmapImageRep(cgImage: context.makeImage()!)
    return bitmap.representation(using: .png, properties: [:])!
}

guard CommandLine.arguments.count == 2 else {
    FileHandle.standardError.write(Data("usage: make-icon.swift <output.iconset>\n".utf8))
    exit(1)
}
let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

// The sizes an .icns holds, each at 1x and 2x.
for points in [16, 32, 128, 256, 512] {
    try png(size: points).write(to: output.appendingPathComponent("icon_\(points)x\(points).png"))
    try png(size: points * 2).write(to: output.appendingPathComponent("icon_\(points)x\(points)@2x.png"))
}
