import AppKit

/// Menu bar icon in the style of macOS 27's own battery: a solid shape whose empty part is see-through, with the
/// percentage and a bolt (charging) or plug (plugged in, not charging) cut out of it.
enum MenuBarIcon {
    private static let size = NSSize(width: 26, height: 12)
    private static let body = NSRect(x: 0, y: 0, width: 23, height: 12)

    static func image(level: Int, isCharging: Bool, isPluggedIn: Bool, isLowPower: Bool, showsPercentage: Bool) -> NSImage {
        let color: NSColor? = isLowPower ? .systemYellow : level <= 20 && !isPluggedIn ? .systemRed : nil
        let symbol = isCharging ? "bolt.fill" : isPluggedIn ? "powerplug.portrait.fill" : nil
        let image = NSImage(size: size, flipped: false) { _ in
            drawBattery(level: level, color: color)
            cutOut(text: showsPercentage ? "\(level)" : "", symbol: symbol)
            return true
        }
        // A template follows the menu bar's colour by itself, but can't hold colours of its own.
        image.isTemplate = color == nil
        image.accessibilityDescription = "Battery \(level)%"
            + (isCharging ? ", charging" : isPluggedIn ? ", power connected" : "") + (isLowPower ? ", Low Power Mode" : "")
        return image
    }

    private static func drawBattery(level: Int, color: NSColor?) {
        let shape = NSBezierPath(roundedRect: body, xRadius: 3.8, yRadius: 3.8)
        let empty = NSColor.labelColor.withAlphaComponent(0.45)
        let filled = body.width * CGFloat(min(100, max(0, level))) / 100

        // The two parts don't overlap, so a coloured charge isn't tinted by the empty part.
        for (color, x, width) in [(color ?? .labelColor, 0, filled), (empty, filled, body.width - filled)] {
            NSGraphicsContext.saveGraphicsState()
            NSRect(x: x, y: 0, width: width, height: body.height).clip()
            color.set()
            shape.fill()
            NSGraphicsContext.restoreGraphicsState()
        }

        // Terminal: the right part of a small circle.
        NSGraphicsContext.saveGraphicsState()
        NSRect(x: 24, y: 0, width: 2, height: size.height).clip()
        (level >= 100 ? color ?? .labelColor : empty).set()
        NSBezierPath(ovalIn: NSRect(x: 21.4, y: 3.8, width: 4.4, height: 4.4)).fill()
        NSGraphicsContext.restoreGraphicsState()
    }

    private static func cutOut(text: String, symbol: String?) {
        let font = NSFont.systemFont(ofSize: 10.5, weight: .bold)
        let string = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: NSColor.black])
        let textWidth = text.isEmpty ? 0 : string.size().width

        let glyph = symbol.flatMap {
            NSImage(systemSymbolName: $0, accessibilityDescription: nil)?
                .withSymbolConfiguration(.init(pointSize: 20, weight: .bold))
        }
        let glyphHeight: CGFloat = text.isEmpty ? 9.5 : 8
        let glyphWidth = glyph.map { glyphHeight * $0.size.width / $0.size.height } ?? 0

        let total = textWidth + glyphWidth
        guard total > 0, let context = NSGraphicsContext.current else { return }
        // "100" with a bolt is wider than the battery.
        let scale = min(1, (body.width - 2.5) / total)

        context.saveGraphicsState()
        let transform = NSAffineTransform()
        transform.translateX(by: body.midX, yBy: body.midY)
        transform.scale(by: scale)
        transform.translateX(by: -total / 2, yBy: 0)
        transform.concat()
        context.compositingOperation = .destinationOut
        if textWidth > 0 {
            // Centre the digits themselves, not the line, which has room for descenders and rounds up by about half a point.
            string.draw(at: NSPoint(x: 0, y: -font.capHeight / 2 + font.descender - 0.5))
        }
        glyph?.draw(in: NSRect(x: textWidth, y: -glyphHeight / 2, width: glyphWidth, height: glyphHeight),
                    from: .zero, operation: .destinationOut, fraction: 1)
        context.restoreGraphicsState()
    }
}
