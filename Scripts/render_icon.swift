#!/usr/bin/env swift
// Рендер іконки Powerline: темний скляний squircle (стиль Respire) зі світінням і блискавкою lime → amber.
// Використання: swift Scripts/render_icon.swift <AppIcon.appiconset>
import AppKit

let output = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first
    ?? "Powerline/Resources/Assets.xcassets/AppIcon.appiconset")

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

let lime = color(0xA8E05F), amber = color(0xFFB547), violet = color(0xC084FC)
let space = CGColorSpace(name: CGColorSpace.sRGB)!

func render(size: Int) -> Data {
    let s = CGFloat(size)
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.scaleBy(x: s / 1024, y: s / 1024)

    // Сітка іконок macOS: тіло 824×824 з відступом 100 pt.
    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    let squircle = CGPath(roundedRect: body, cornerWidth: 185, cornerHeight: 185, transform: nil)

    // Тінь під тілом.
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 30, color: color(0x000000, 0.45))
    ctx.addPath(squircle)
    ctx.setFillColor(color(0x0B0B0E))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.clip()
    // Глибокий фон.
    ctx.drawLinearGradient(CGGradient(colorsSpace: space, colors: [color(0x1B1A22), color(0x0B0B0E)] as CFArray,
                                      locations: [0, 1])!,
                           start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])
    // Світіння.
    for (center, radius, glow) in [(CGPoint(x: 330, y: 760), 520.0, lime), (CGPoint(x: 760, y: 260), 460.0, amber),
                                   (CGPoint(x: 820, y: 820), 300.0, violet)] {
        ctx.drawRadialGradient(CGGradient(colorsSpace: space, colors: [glow.copy(alpha: 0.26)!, glow.copy(alpha: 0)!] as CFArray,
                                          locations: [0, 1])!,
                               startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [])
    }
    // Верхній скляний відблиск і обводка.
    ctx.drawLinearGradient(CGGradient(colorsSpace: space, colors: [color(0xFFFFFF, 0.10), color(0xFFFFFF, 0)] as CFArray,
                                      locations: [0, 1])!,
                           start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 560), options: [])
    ctx.restoreGState()
    ctx.addPath(CGPath(roundedRect: body.insetBy(dx: 2, dy: 2), cornerWidth: 183, cornerHeight: 183, transform: nil))
    ctx.setStrokeColor(color(0xFFFFFF, 0.12))
    ctx.setLineWidth(4)
    ctx.strokePath()

    // Блискавка: SF Symbol як маска для градієнта lime → amber.
    let config = NSImage.SymbolConfiguration(pointSize: 470, weight: .bold)
    if let symbol = NSImage(systemSymbolName: "bolt.fill", accessibilityDescription: nil)?.withSymbolConfiguration(config) {
        let symbolSize = symbol.size
        let rect = CGRect(x: 512 - symbolSize.width / 2, y: 512 - symbolSize.height / 2,
                          width: symbolSize.width, height: symbolSize.height)
        var proposed = CGRect(origin: .zero, size: symbolSize)
        if let mask = symbol.cgImage(forProposedRect: &proposed, context: nil, hints: nil) {
            ctx.saveGState()
            ctx.setShadow(offset: .zero, blur: 60, color: lime.copy(alpha: 0.55))
            ctx.beginTransparencyLayer(auxiliaryInfo: nil)
            ctx.clip(to: rect, mask: mask)
            ctx.drawLinearGradient(CGGradient(colorsSpace: space, colors: [lime, amber] as CFArray, locations: [0, 1])!,
                                   start: CGPoint(x: rect.minX, y: rect.maxY), end: CGPoint(x: rect.maxX, y: rect.minY),
                                   options: [])
            ctx.endTransparencyLayer()
            ctx.restoreGState()
        }
    }

    let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    return rep.representation(using: .png, properties: [:])!
}

struct Entry { let size: Int; let scale: Int }
let entries = [16, 32, 128, 256, 512].flatMap { [Entry(size: $0, scale: 1), Entry(size: $0, scale: 2)] }
var images: [[String: String]] = []
for entry in entries {
    let pixels = entry.size * entry.scale
    let name = "icon_\(entry.size)x\(entry.size)\(entry.scale == 2 ? "@2x" : "").png"
    try! render(size: pixels).write(to: output.appendingPathComponent(name))
    images.append(["idiom": "mac", "scale": "\(entry.scale)x", "size": "\(entry.size)x\(entry.size)", "filename": name])
}
let contents: [String: Any] = ["images": images, "info": ["author": "render_icon.swift", "version": 1]]
let json = try! JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
try! json.write(to: output.appendingPathComponent("Contents.json"))
print("icon: \(entries.count) PNG → \(output.path)")
