import AppKit

enum SatelliteStatusIcon {
    static func make(for level: HealthLevel) -> NSImage {
        let size = NSSize(width: 22, height: 22)

        if let source = loadDishIcon() {
            return tinted(source, color: level.iconColor, size: size)
        }

        return fallbackIcon(for: level, size: size)
    }

    private static func loadDishIcon() -> NSImage? {
        if let url = Bundle.main.url(forResource: "starlink-dish-icon", withExtension: "png") {
            return NSImage(contentsOf: url)
        }

        #if SWIFT_PACKAGE
        if let url = Bundle.module.url(forResource: "starlink-dish-icon", withExtension: "png") {
            return NSImage(contentsOf: url)
        }
        #endif

        return nil
    }

    private static func tinted(_ source: NSImage, color: NSColor, size: NSSize) -> NSImage {
        let image = NSImage(size: size)
        image.lockFocus()
        defer { image.unlockFocus() }

        let rect = NSRect(origin: .zero, size: size)
        color.setFill()
        rect.fill()
        source.draw(in: rect, from: .zero, operation: .destinationIn, fraction: 1.0)

        image.isTemplate = false
        return image
    }

    private static func fallbackIcon(for level: HealthLevel, size: NSSize) -> NSImage {
        let image = NSImage(size: size)
        image.lockFocus()
        defer { image.unlockFocus() }

        let color = level.iconColor
        color.setStroke()
        color.withAlphaComponent(0.18).setFill()

        let dish = NSBezierPath(roundedRect: NSRect(x: 3.0, y: 9.0, width: 16.0, height: 8.0), xRadius: 2.0, yRadius: 2.0)
        dish.lineWidth = 1.5
        dish.fill()
        dish.stroke()

        let mast = NSBezierPath()
        mast.lineWidth = 1.4
        mast.move(to: NSPoint(x: 11.0, y: 9.0))
        mast.line(to: NSPoint(x: 11.0, y: 5.2))
        mast.move(to: NSPoint(x: 5.0, y: 2.5))
        mast.line(to: NSPoint(x: 11.0, y: 5.2))
        mast.line(to: NSPoint(x: 17.0, y: 2.5))
        mast.stroke()

        image.isTemplate = false
        return image
    }
}

private extension HealthLevel {
    var iconColor: NSColor {
        switch self {
        case .good:
            return NSColor.systemGreen
        case .warning:
            return NSColor.systemOrange
        case .critical:
            return NSColor.systemRed
        case .unknown:
            return NSColor.systemGray
        }
    }
}
