import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let size = 1024
let colorSpace = CGColorSpaceCreateDeviceRGB()

guard let context = CGContext(
    data: nil,
    width: size,
    height: size,
    bitsPerComponent: 8,
    bytesPerRow: 0,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else {
    fatalError("Unable to create bitmap context")
}

func rgba(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(red: red, green: green, blue: blue, alpha: alpha)
}

func midpoint(_ a: CGPoint, _ b: CGPoint) -> CGPoint {
    CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
}

func roundedPolygon(_ points: [CGPoint], radius: CGFloat) -> CGPath {
    let path = CGMutablePath()
    let count = points.count
    guard count >= 3 else { return path }

    path.move(to: midpoint(points[0], points[1]))
    for index in 1...count {
        let current = points[index % count]
        let next = points[(index + 1) % count]
        path.addArc(tangent1End: current, tangent2End: next, radius: radius)
    }
    path.closeSubpath()
    return path
}

func starPath(center: CGPoint, radius: CGFloat, waist: CGFloat) -> CGPath {
    let path = CGMutablePath()
    for index in 0..<8 {
        let angle = CGFloat(index) * .pi / 4 - .pi / 2
        let currentRadius = index.isMultiple(of: 2) ? radius : waist
        let point = CGPoint(
            x: center.x + cos(angle) * currentRadius,
            y: center.y + sin(angle) * currentRadius
        )
        if index == 0 {
            path.move(to: point)
        } else {
            path.addLine(to: point)
        }
    }
    path.closeSubpath()
    return path
}

let iconRect = CGRect(x: 100, y: 100, width: 824, height: 824)
let iconPath = CGPath(
    roundedRect: iconRect,
    cornerWidth: 185,
    cornerHeight: 185,
    transform: nil
)

// Soft shadow under the icon tile.
context.saveGState()
context.setShadow(
    offset: CGSize(width: 0, height: -16),
    blur: 30,
    color: rgba(0, 0.08, 0.2, 0.32)
)
context.addPath(iconPath)
context.setFillColor(rgba(0.10, 0.42, 0.92))
context.fillPath()
context.restoreGState()

// Gradient tile.
context.saveGState()
context.addPath(iconPath)
context.clip()

let backgroundGradient = CGGradient(
    colorsSpace: colorSpace,
    colors: [
        rgba(0.16, 0.43, 0.98),
        rgba(0.10, 0.62, 0.94),
        rgba(0.05, 0.79, 0.69)
    ] as CFArray,
    locations: [0.0, 0.52, 1.0]
)!

context.drawLinearGradient(
    backgroundGradient,
    start: CGPoint(x: 150, y: 900),
    end: CGPoint(x: 900, y: 120),
    options: []
)

let highlight = CGGradient(
    colorsSpace: colorSpace,
    colors: [
        rgba(1, 1, 1, 0.24),
        rgba(1, 1, 1, 0.0)
    ] as CFArray,
    locations: [0.0, 1.0]
)!

context.drawRadialGradient(
    highlight,
    startCenter: CGPoint(x: 280, y: 850),
    startRadius: 0,
    endCenter: CGPoint(x: 280, y: 850),
    endRadius: 560,
    options: []
)

let vignette = CGGradient(
    colorsSpace: colorSpace,
    colors: [
        rgba(0.0, 0.12, 0.32, 0.0),
        rgba(0.0, 0.12, 0.32, 0.22)
    ] as CFArray,
    locations: [0.0, 1.0]
)!

context.drawLinearGradient(
    vignette,
    start: CGPoint(x: 430, y: 650),
    end: CGPoint(x: 900, y: 120),
    options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
)

context.restoreGState()

// Inner rim highlight.
context.saveGState()
context.addPath(iconPath)
context.setStrokeColor(rgba(1, 1, 1, 0.20))
context.setLineWidth(5)
context.strokePath()
context.restoreGState()

// Broom.
context.saveGState()
context.addPath(iconPath)
context.clip()

let white = rgba(1, 1, 1, 1)
let bristlePoints = [
    CGPoint(x: 508, y: 484),
    CGPoint(x: 402, y: 576),
    CGPoint(x: 205, y: 456),
    CGPoint(x: 417, y: 272)
]
let bristlePath = roundedPolygon(bristlePoints, radius: 28)

context.saveGState()
context.setShadow(
    offset: CGSize(width: 0, height: -12),
    blur: 22,
    color: rgba(0.0, 0.18, 0.38, 0.28)
)
context.addPath(bristlePath)
context.setFillColor(white)
context.fillPath()
context.restoreGState()

// Bristle grooves.
context.saveGState()
context.addPath(bristlePath)
context.clip()
context.setStrokeColor(rgba(0.08, 0.45, 0.86, 0.34))
context.setLineWidth(10)
context.setLineCap(.round)

for t in [0.2, 0.4, 0.6, 0.8] as [CGFloat] {
    let top = CGPoint(
        x: 508 + (402 - 508) * t,
        y: 484 + (576 - 484) * t
    )
    let bottom = CGPoint(
        x: 417 + (205 - 417) * t,
        y: 272 + (456 - 272) * t
    )
    context.move(to: top)
    context.addLine(to: bottom)
}
context.strokePath()
context.restoreGState()

// Handle.
context.saveGState()
context.setShadow(
    offset: CGSize(width: 0, height: -10),
    blur: 18,
    color: rgba(0.0, 0.18, 0.38, 0.24)
)
context.setStrokeColor(white)
context.setLineWidth(58)
context.setLineCap(.round)
context.move(to: CGPoint(x: 672, y: 782))
context.addLine(to: CGPoint(x: 452, y: 526))
context.strokePath()
context.restoreGState()

// Collar connecting handle and bristles.
context.setStrokeColor(white)
context.setLineWidth(34)
context.setLineCap(.round)
context.move(to: CGPoint(x: 508, y: 484))
context.addLine(to: CGPoint(x: 402, y: 576))
context.strokePath()

// Sparkles.
let sparkles: [(CGPoint, CGFloat, CGFloat)] = [
    (CGPoint(x: 262, y: 766), 62, 15),
    (CGPoint(x: 360, y: 660), 34, 9),
    (CGPoint(x: 768, y: 360), 30, 8),
    (CGPoint(x: 706, y: 278), 15, 4)
]

for (center, radius, waist) in sparkles {
    context.saveGState()
    context.setShadow(
        offset: .zero,
        blur: 16,
        color: rgba(1, 1, 1, 0.55)
    )
    context.addPath(starPath(center: center, radius: radius, waist: waist))
    context.setFillColor(rgba(1, 1, 1, 0.97))
    context.fillPath()
    context.restoreGState()
}

context.restoreGState()

guard let image = context.makeImage() else {
    fatalError("Unable to create icon image")
}

let outputPath = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "Resources/icon-1024.png"
let outputURL = URL(fileURLWithPath: outputPath)

guard let destination = CGImageDestinationCreateWithURL(
    outputURL as CFURL,
    UTType.png.identifier as CFString,
    1,
    nil
) else {
    fatalError("Unable to create PNG destination at \(outputPath)")
}

CGImageDestinationAddImage(destination, image, nil)
guard CGImageDestinationFinalize(destination) else {
    fatalError("Unable to write icon PNG")
}

print("Wrote \(outputPath)")
