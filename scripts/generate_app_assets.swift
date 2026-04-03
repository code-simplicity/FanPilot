import AppKit
import Foundation

struct AssetWriter {
    let root: URL
    let fileManager = FileManager.default

    func run() throws {
        try fileManager.createDirectory(at: root, withIntermediateDirectories: true)
        try writeJSON(
            [
                "info": [
                    "author": "xcode",
                    "version": 1,
                ],
            ],
            to: root.appendingPathComponent("Contents.json")
        )

        try writeAppIconSet()
        try writeMenuBarSet(name: "MenuBarFan", style: .fan)
        try writeMenuBarSet(name: "MenuBarGauge", style: .gauge)
        try writeMenuBarSet(name: "MenuBarThermometer", style: .thermometer)
    }

    private func writeAppIconSet() throws {
        let iconsetURL = root.appendingPathComponent("AppIcon.appiconset", isDirectory: true)
        try fileManager.createDirectory(at: iconsetURL, withIntermediateDirectories: true)

        let sizes: [(String, CGFloat)] = [
            ("appicon-16.png", 8),
            ("appicon-32.png", 16),
            ("appicon-32@2x.png", 32),
            ("appicon-128.png", 64),
            ("appicon-128@2x.png", 128),
            ("appicon-256.png", 128),
            ("appicon-256@2x.png", 256),
            ("appicon-512.png", 256),
            ("appicon-512@2x.png", 512),
        ]

        for (fileName, size) in sizes {
            try writePNG(drawAppIcon(size: size), to: iconsetURL.appendingPathComponent(fileName))
        }

        try writeJSON(
            [
                "images": [
                    ["idiom": "mac", "scale": "1x", "size": "16x16", "filename": "appicon-16.png"],
                    ["idiom": "mac", "scale": "2x", "size": "16x16", "filename": "appicon-32.png"],
                    ["idiom": "mac", "scale": "1x", "size": "32x32", "filename": "appicon-32.png"],
                    ["idiom": "mac", "scale": "2x", "size": "32x32", "filename": "appicon-32@2x.png"],
                    ["idiom": "mac", "scale": "1x", "size": "128x128", "filename": "appicon-128.png"],
                    ["idiom": "mac", "scale": "2x", "size": "128x128", "filename": "appicon-128@2x.png"],
                    ["idiom": "mac", "scale": "1x", "size": "256x256", "filename": "appicon-256.png"],
                    ["idiom": "mac", "scale": "2x", "size": "256x256", "filename": "appicon-256@2x.png"],
                    ["idiom": "mac", "scale": "1x", "size": "512x512", "filename": "appicon-512.png"],
                    ["idiom": "mac", "scale": "2x", "size": "512x512", "filename": "appicon-512@2x.png"],
                ],
                "info": [
                    "author": "xcode",
                    "version": 1,
                ],
            ],
            to: iconsetURL.appendingPathComponent("Contents.json")
        )
    }

    private func writeMenuBarSet(name: String, style: MenuBarStyle) throws {
        let imageSetURL = root.appendingPathComponent("\(name).imageset", isDirectory: true)
        try fileManager.createDirectory(at: imageSetURL, withIntermediateDirectories: true)

        try writePNG(drawMenuBarIcon(size: 18, style: style), to: imageSetURL.appendingPathComponent("\(name.lowercased())-18.png"))
        try writePNG(drawMenuBarIcon(size: 36, style: style), to: imageSetURL.appendingPathComponent("\(name.lowercased())-36.png"))

        try writeJSON(
            [
                "images": [
                    ["filename": "\(name.lowercased())-18.png", "idiom": "mac", "scale": "1x"],
                    ["filename": "\(name.lowercased())-36.png", "idiom": "mac", "scale": "2x"],
                ],
                "info": [
                    "author": "xcode",
                    "version": 1,
                ],
                "properties": [
                    "template-rendering-intent": "template",
                ],
            ],
            to: imageSetURL.appendingPathComponent("Contents.json")
        )
    }

    private func drawAppIcon(size: CGFloat) -> NSImage {
        let image = NSImage(size: NSSize(width: size, height: size))
        image.lockFocus()

        let bounds = NSRect(x: 0, y: 0, width: size, height: size)
        let background = NSBezierPath(roundedRect: bounds, xRadius: size * 0.24, yRadius: size * 0.24)
        NSColor(calibratedRed: 0.06, green: 0.10, blue: 0.16, alpha: 1).setFill()
        background.fill()

        let topGlow = NSGradient(
            colors: [
                NSColor(calibratedRed: 0.38, green: 0.76, blue: 0.98, alpha: 1),
                NSColor(calibratedRed: 0.20, green: 0.43, blue: 0.91, alpha: 1),
                NSColor(calibratedRed: 0.10, green: 0.15, blue: 0.28, alpha: 1),
            ]
        )
        topGlow?.draw(in: background, angle: 90)

        let sheenRect = bounds.insetBy(dx: size * 0.08, dy: size * 0.08)
        let sheen = NSBezierPath(roundedRect: sheenRect, xRadius: size * 0.18, yRadius: size * 0.18)
        NSColor.white.withAlphaComponent(0.08).setFill()
        sheen.fill()

        let coreRect = bounds.insetBy(dx: size * 0.18, dy: size * 0.18)
        let core = NSBezierPath(roundedRect: coreRect, xRadius: size * 0.17, yRadius: size * 0.17)
        let coreGradient = NSGradient(
            colors: [
                NSColor.white.withAlphaComponent(0.94),
                NSColor(calibratedRed: 0.84, green: 0.92, blue: 1.0, alpha: 0.96),
            ]
        )
        coreGradient?.draw(in: core, angle: 90)

        let ringRect = bounds.insetBy(dx: size * 0.245, dy: size * 0.245)
        let ring = NSBezierPath(ovalIn: ringRect)
        ring.lineWidth = size * 0.062
        NSColor(calibratedRed: 0.08, green: 0.16, blue: 0.30, alpha: 0.84).setStroke()
        ring.stroke()

        let bladeLength = size * 0.13
        let hubRadius = size * 0.072
        NSColor(calibratedRed: 0.07, green: 0.17, blue: 0.33, alpha: 0.92).setFill()
        for angle in stride(from: -18.0, to: 342.0, by: 120.0) {
            var transform = AffineTransform()
            transform.translate(x: size / 2, y: size / 2)
            transform.rotate(byDegrees: angle)

            let blade = NSBezierPath()
            blade.move(to: NSPoint(x: hubRadius * 0.25, y: hubRadius * 0.72))
            blade.curve(
                to: NSPoint(x: bladeLength, y: hubRadius * 0.22),
                controlPoint1: NSPoint(x: bladeLength * 0.32, y: hubRadius * 0.92),
                controlPoint2: NSPoint(x: bladeLength * 0.92, y: hubRadius * 0.65)
            )
            blade.line(to: NSPoint(x: bladeLength * 0.66, y: -hubRadius * 0.72))
            blade.curve(
                to: NSPoint(x: 0, y: -hubRadius * 0.55),
                controlPoint1: NSPoint(x: bladeLength * 0.3, y: -hubRadius * 0.78),
                controlPoint2: NSPoint(x: hubRadius * 0.16, y: -hubRadius * 0.76)
            )
            blade.close()
            blade.transform(using: transform)
            blade.fill()
        }

        let hub = NSBezierPath(ovalIn: NSRect(x: size / 2 - hubRadius, y: size / 2 - hubRadius, width: hubRadius * 2, height: hubRadius * 2))
        NSColor(calibratedRed: 0.33, green: 0.70, blue: 0.97, alpha: 1).setFill()
        hub.fill()

        image.unlockFocus()
        return image
    }

    private func drawMenuBarIcon(size: CGFloat, style: MenuBarStyle) -> NSImage {
        let image = NSImage(size: NSSize(width: size, height: size))
        image.isTemplate = true
        image.lockFocus()

        NSColor.white.setStroke()
        NSColor.white.setFill()

        let lineWidth = max(1.45, size * 0.09)

        switch style {
        case .fan:
            let ringRect = NSRect(x: size * 0.14, y: size * 0.14, width: size * 0.72, height: size * 0.72)
            let ring = NSBezierPath(ovalIn: ringRect)
            ring.lineWidth = lineWidth
            ring.stroke()

            for angle in stride(from: -18.0, to: 342.0, by: 120.0) {
                var transform = AffineTransform()
                transform.translate(x: size / 2, y: size / 2)
                transform.rotate(byDegrees: angle)

                let blade = NSBezierPath()
                blade.move(to: NSPoint(x: 0, y: size * 0.085))
                blade.curve(
                    to: NSPoint(x: size * 0.19, y: size * 0.12),
                    controlPoint1: NSPoint(x: size * 0.06, y: size * 0.16),
                    controlPoint2: NSPoint(x: size * 0.17, y: size * 0.16)
                )
                blade.line(to: NSPoint(x: size * 0.12, y: -size * 0.11))
                blade.close()
                blade.transform(using: transform)
                blade.fill()
            }

            let hub = NSBezierPath(ovalIn: NSRect(x: size * 0.44, y: size * 0.44, width: size * 0.12, height: size * 0.12))
            hub.fill()

        case .gauge:
            let arc = NSBezierPath()
            arc.appendArc(
                withCenter: NSPoint(x: size / 2, y: size * 0.42),
                radius: size * 0.28,
                startAngle: 180,
                endAngle: 0,
                clockwise: false
            )
            arc.lineWidth = lineWidth
            arc.stroke()

            let needle = NSBezierPath()
            needle.move(to: NSPoint(x: size / 2, y: size * 0.42))
            needle.line(to: NSPoint(x: size * 0.73, y: size * 0.66))
            needle.lineWidth = lineWidth
            needle.stroke()

            let hub = NSBezierPath(ovalIn: NSRect(x: size * 0.42, y: size * 0.34, width: size * 0.16, height: size * 0.16))
            hub.fill()

        case .thermometer:
            let stem = NSBezierPath(roundedRect: NSRect(x: size * 0.43, y: size * 0.28, width: size * 0.14, height: size * 0.42), xRadius: size * 0.07, yRadius: size * 0.07)
            stem.lineWidth = lineWidth
            stem.stroke()

            let fill = NSBezierPath(roundedRect: NSRect(x: size * 0.455, y: size * 0.31, width: size * 0.09, height: size * 0.22), xRadius: size * 0.045, yRadius: size * 0.045)
            fill.fill()

            let bulb = NSBezierPath(ovalIn: NSRect(x: size * 0.31, y: size * 0.08, width: size * 0.38, height: size * 0.38))
            bulb.lineWidth = lineWidth
            bulb.stroke()
            bulb.fill()
        }

        image.unlockFocus()
        return image
    }

    private func writeJSON(_ object: Any, to url: URL) throws {
        let data = try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: url)
    }

    private func writePNG(_ image: NSImage, to url: URL) throws {
        guard
            let tiff = image.tiffRepresentation,
            let bitmap = NSBitmapImageRep(data: tiff),
            let data = bitmap.representation(using: .png, properties: [:])
        else {
            throw NSError(domain: "FanPilotAssets", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to encode PNG for \(url.lastPathComponent)"])
        }

        try data.write(to: url)
    }
}

enum MenuBarStyle {
    case fan
    case gauge
    case thermometer
}

let root = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "apps/FanPilotApp/Resources/Assets.xcassets", isDirectory: true)
try AssetWriter(root: root).run()
