import AppKit
import CoreGraphics
import Foundation

let args = CommandLine.arguments
guard args.count >= 2 else {
    fputs("Usage: swift generate-icon.swift <output.iconset>\n", stderr)
    exit(1)
}

let iconsetURL = URL(fileURLWithPath: args[1], isDirectory: true)
try FileManager.default.createDirectory(at: iconsetURL, withIntermediateDirectories: true)

let specs: [(name: String, pixels: Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024),
]

func drawIcon(size: Int) -> Data? {
    let s = CGFloat(size)
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return nil }

    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    guard let nsCtx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
    NSGraphicsContext.current = nsCtx
    let cg = nsCtx.cgContext

    let inset = s * 0.085
    let cardRect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let corner = cardRect.width * 0.225
    let squircle = CGPath(roundedRect: cardRect, cornerWidth: corner, cornerHeight: corner, transform: nil)

    // Background gradient (Catppuccin/TokyoNight inspired deep slate)
    cg.saveGState()
    cg.addPath(squircle)
    cg.clip()
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bgColors = [
        CGColor(red: 0.14, green: 0.15, blue: 0.24, alpha: 1.0),
        CGColor(red: 0.09, green: 0.10, blue: 0.16, alpha: 1.0),
    ] as CFArray
    if let gradient = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 1.0]) {
        cg.drawLinearGradient(
            gradient,
            start: CGPoint(x: cardRect.midX, y: cardRect.maxY),
            end: CGPoint(x: cardRect.midX, y: cardRect.minY),
            options: []
        )
    }

    // Subtle inner border
    cg.addPath(squircle)
    cg.setStrokeColor(CGColor(red: 0.56, green: 0.62, blue: 0.88, alpha: 0.28))
    cg.setLineWidth(max(1.0, s * 0.015))
    cg.strokePath()

    // Decorative syntax token bars in background
    let barHeight = s * 0.042
    let barRadius = barHeight * 0.5
    let rows: [(y: CGFloat, segs: [(x: CGFloat, w: CGFloat, r: CGFloat, g: CGFloat, b: CGFloat)])] = [
        (0.73, [(0.20, 0.16, 0.79, 0.65, 0.97), (0.39, 0.26, 0.54, 0.71, 0.98)]),
        (0.64, [(0.25, 0.22, 0.95, 0.55, 0.66), (0.50, 0.28, 0.65, 0.89, 0.63)]),
        (0.30, [(0.25, 0.30, 0.98, 0.70, 0.53), (0.58, 0.18, 0.54, 0.71, 0.98)]),
        (0.21, [(0.20, 0.18, 0.79, 0.65, 0.97)]),
    ]
    for row in rows {
        for seg in row.segs {
            let rect = CGRect(x: s * seg.x, y: s * row.y, width: s * seg.w, height: barHeight)
            let p = CGPath(roundedRect: rect, cornerWidth: barRadius, cornerHeight: barRadius, transform: nil)
            cg.addPath(p)
            cg.setFillColor(CGColor(red: seg.r, green: seg.g, blue: seg.b, alpha: 0.35))
            cg.fillPath()
        }
    }

    // Center "</>" badge glyph
    let fontSize = s * 0.28
    let font = NSFont.monospacedSystemFont(ofSize: fontSize, weight: .bold)
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = .center

    let attrText = NSMutableAttributedString(string: "</>", attributes: [
        .font: font,
        .paragraphStyle: paragraph,
    ])
    attrText.addAttribute(.foregroundColor, value: NSColor(calibratedRed: 0.54, green: 0.71, blue: 0.98, alpha: 1.0), range: NSRange(location: 0, length: 1))
    attrText.addAttribute(.foregroundColor, value: NSColor(calibratedRed: 0.96, green: 0.66, blue: 0.50, alpha: 1.0), range: NSRange(location: 1, length: 1))
    attrText.addAttribute(.foregroundColor, value: NSColor(calibratedRed: 0.79, green: 0.65, blue: 0.97, alpha: 1.0), range: NSRange(location: 2, length: 1))

    let textSize = attrText.size()
    let textRect = CGRect(
        x: (s - textSize.width) / 2.0,
        y: (s - textSize.height) / 2.0 - s * 0.01,
        width: textSize.width,
        height: textSize.height
    )
    attrText.draw(in: textRect)

    cg.restoreGState()
    return rep.representation(using: .png, properties: [:])
}

for spec in specs {
    guard let png = drawIcon(size: spec.pixels) else {
        fputs("Failed to render \(spec.name)\n", stderr)
        exit(1)
    }
    try png.write(to: iconsetURL.appendingPathComponent(spec.name))
}
