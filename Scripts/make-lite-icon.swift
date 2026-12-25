// Generates the LumaBox app icon entirely in code (no source artwork).
// Usage: swift Scripts/make-lite-icon.swift <output-directory>
import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "."
try FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

func cg(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha)
}

func gradient(_ colors: [CGColor], _ stops: [CGFloat]) -> CGGradient {
    CGGradient(colorsSpace: colorSpace, colors: colors as CFArray, locations: stops)!
}

func render(_ px: Int) -> CGImage {
    let side = CGFloat(px)
    let scale = side / 1024
    let ctx = CGContext(data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0,
                        space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high
    ctx.scaleBy(x: scale, y: scale)

    let plate = CGRect(x: 100, y: 100, width: 824, height: 824)
    let platePath = CGPath(roundedRect: plate, cornerWidth: 188, cornerHeight: 188, transform: nil)

    // A soft, modern cinema palette: deep indigo to electric violet to coral.
    ctx.saveGState()
    ctx.addPath(platePath)
    ctx.clip()
    ctx.drawLinearGradient(gradient([cg(0x21145E), cg(0x5B2BE0), cg(0xFF4D7A)],
                                    [0, 0.48, 1]),
                           start: CGPoint(x: 150, y: 930), end: CGPoint(x: 890, y: 120), options: [])

    // Warm light pooling behind the play mark.
    ctx.drawRadialGradient(gradient([cg(0xFFF1E0, 0.42), cg(0xFFD5B8, 0.16), cg(0xFFD5B8, 0)],
                                    [0, 0.45, 1]),
                           startCenter: CGPoint(x: 512, y: 520), startRadius: 10,
                           endCenter: CGPoint(x: 512, y: 520), endRadius: 390, options: [])

    // Darken the lower edge for depth.
    ctx.drawLinearGradient(gradient([cg(0x09061C, 0), cg(0x09061C, 0.34)], [0, 1]),
                           start: CGPoint(x: 512, y: 430), end: CGPoint(x: 512, y: 100), options: [])

    // A faint diagonal light sweep across the glass.
    ctx.saveGState()
    ctx.translateBy(x: 220, y: 40)
    ctx.rotate(by: -0.48)
    let sweep = CGPath(roundedRect: CGRect(x: -100, y: 0, width: 470, height: 1400),
                       cornerWidth: 235, cornerHeight: 235, transform: nil)
    ctx.addPath(sweep)
    ctx.clip()
    ctx.drawLinearGradient(gradient([cg(0xFFFFFF, 0.20), cg(0xFFFFFF, 0.03), cg(0xFFFFFF, 0)],
                                    [0, 0.55, 1]),
                           start: CGPoint(x: 0, y: 700), end: CGPoint(x: 360, y: 700), options: [])
    ctx.restoreGState()

    // Frosted "screen" panel.
    let panel = CGRect(x: 220, y: 220, width: 584, height: 584)
    let panelPath = CGPath(roundedRect: panel, cornerWidth: 154, cornerHeight: 154, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 46, color: cg(0x09051C, 0.30))
    ctx.addPath(panelPath)
    ctx.setFillColor(cg(0xFFFFFF, 0.10))
    ctx.fillPath()
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addPath(panelPath)
    ctx.clip()
    ctx.drawLinearGradient(gradient([cg(0xFFFFFF, 0.21), cg(0xFFFFFF, 0.055)], [0, 1]),
                           start: CGPoint(x: 280, y: 800), end: CGPoint(x: 760, y: 220), options: [])
    ctx.addPath(panelPath)
    ctx.setStrokeColor(cg(0xFFFFFF, 0.30))
    ctx.setLineWidth(3)
    ctx.strokePath()
    ctx.restoreGState()

    // Bold, rounded play mark.
    let triangle = CGMutablePath()
    triangle.move(to: CGPoint(x: 392, y: 344))
    triangle.addLine(to: CGPoint(x: 392, y: 680))
    triangle.addLine(to: CGPoint(x: 656, y: 512))
    triangle.closeSubpath()
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 46, color: cg(0x240A45, 0.42))
    ctx.addPath(triangle)
    ctx.setFillColor(cg(0xFFFFFF))
    ctx.fillPath()
    ctx.addPath(triangle)
    ctx.setStrokeColor(cg(0xFFFFFF))
    ctx.setLineWidth(54)
    ctx.setLineJoin(.round)
    ctx.strokePath()
    ctx.restoreGState()

    // A very soft warm tint on the play mark's lower edge.
    ctx.saveGState()
    ctx.addPath(triangle)
    ctx.setStrokeColor(cg(0xFFFFFF))
    ctx.setLineWidth(48)
    ctx.setLineJoin(.round)
    ctx.replacePathWithStrokedPath()
    ctx.clip()
    ctx.drawLinearGradient(gradient([cg(0xFFFFFF, 0), cg(0xFFD4D9, 0.42)], [0, 1]),
                           start: CGPoint(x: 512, y: 640), end: CGPoint(x: 512, y: 362), options: [])
    ctx.restoreGState()

    // A small four-point glint in the upper-right corner.
    let star = CGMutablePath()
    let starCenter = CGPoint(x: 770, y: 772)
    let r1: CGFloat = 36
    let r2: CGFloat = 9
    for i in 0..<8 {
        let angle = CGFloat(i) * .pi / 4
        let radius = i % 2 == 0 ? r1 : r2
        let point = CGPoint(x: starCenter.x + cos(angle) * radius,
                            y: starCenter.y + sin(angle) * radius)
        if i == 0 { star.move(to: point) } else { star.addLine(to: point) }
    }
    star.closeSubpath()
    ctx.addPath(star)
    ctx.setFillColor(cg(0xFFFFFF, 0.92))
    ctx.fillPath()
    ctx.restoreGState()

    // Thin rim light around the squircle.
    ctx.saveGState()
    ctx.addPath(platePath)
    ctx.clip()
    ctx.addPath(platePath)
    ctx.setStrokeColor(cg(0xFFFFFF, 0.30))
    ctx.setLineWidth(5)
    ctx.strokePath()
    ctx.restoreGState()

    return ctx.makeImage()!
}

func writePNG(_ image: CGImage, to path: String) {
    let url = URL(fileURLWithPath: path) as CFURL
    guard let destination = CGImageDestinationCreateWithURL(url, UTType.png.identifier as CFString, 1, nil) else {
        fatalError("cannot create \(path)")
    }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else { fatalError("cannot write \(path)") }
}

let iconset = (out as NSString).appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(atPath: iconset)
try FileManager.default.createDirectory(atPath: iconset, withIntermediateDirectories: true)

let sizes: [(String, Int)] = [
    ("16x16", 16), ("16x16@2x", 32),
    ("32x32", 32), ("32x32@2x", 64),
    ("128x128", 128), ("128x128@2x", 256),
    ("256x256", 256), ("256x256@2x", 512),
    ("512x512", 512), ("512x512@2x", 1024),
]
for (name, px) in sizes {
    writePNG(render(px), to: "\(iconset)/icon_\(name).png")
}
writePNG(render(640), to: (out as NSString).appendingPathComponent("AppIconArt.png"))
writePNG(render(1024), to: (out as NSString).appendingPathComponent("preview-1024.png"))

let task = Process()
task.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
task.arguments = ["-c", "icns", iconset, "-o", (out as NSString).appendingPathComponent("AppIcon.icns")]
try task.run()
task.waitUntilExit()
if task.terminationStatus != 0 { fatalError("iconutil failed") }
