import AppKit

enum Eye {
    // Time in milliseconds, then eyelid opening. The upper lid moves faster on the way down.
    static let frames: [(Int, CGFloat)] = [
        (0, 1), (25, 0.91), (50, 0.65), (75, 0.27), (100, 0),
        (142, 0.1), (168, 0.32), (194, 0.59), (220, 0.82), (246, 0.96), (275, 1)
    ]

    static func draw(_ c: CGContext, opening: CGFloat, tile: Bool) {
        let black = CGColor(gray: 0.025, alpha: 1)
        let white = CGColor(gray: 1, alpha: 1)
        c.saveGState()
        defer { c.restoreGState() }
        if tile {
            let box = CGRect(x: 9, y: 9, width: 82, height: 82)
            c.setFillColor(black)
            c.addPath(CGPath(roundedRect: box, cornerWidth: 19, cornerHeight: 19, transform: nil))
            c.fillPath()
            c.translateBy(x: 14, y: 14)
            c.scaleBy(x: 0.72, y: 0.72)
        }
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 6, y: 50))
        let bottom: CGFloat = 29 - opening * 9
        path.addCurve(to: CGPoint(x: 94, y: 50), control1: CGPoint(x: 31, y: bottom + 2),
                      control2: CGPoint(x: 66, y: bottom - 2))
        path.addCurve(to: CGPoint(x: 6, y: 50), control1: CGPoint(x: 66, y: bottom - 2 + 67 * opening),
                      control2: CGPoint(x: 31, y: bottom + 2 + 63 * opening))
        path.closeSubpath()
        c.setLineJoin(.round)
        c.setLineWidth(tile ? 4.2 : 7.2)
        c.setStrokeColor(tile ? white : black)
        if opening > 0 {
            c.saveGState()
            c.addPath(path)
            c.clip()
            if tile { c.setFillColor(white); c.fill(CGRect(x: 0, y: 0, width: 100, height: 100)) }
            c.setFillColor(black)
            c.fillEllipse(in: CGRect(x: 30, y: 32, width: 40, height: 40))
            if !tile { c.setBlendMode(.clear) }
            c.setFillColor(white)
            c.fillEllipse(in: CGRect(x: 39, y: 54, width: 11, height: 11))
            if tile { c.fillEllipse(in: CGRect(x: 51.5, y: 51, width: 4, height: 4)) }
            c.restoreGState()
        }
        c.addPath(path)
        c.strokePath()
    }

    static func image(_ opening: CGFloat) -> NSImage {
        let image = NSImage(size: NSSize(width: 21, height: 21), flipped: false) { box in
            guard let c = NSGraphicsContext.current?.cgContext else { return false }
            c.saveGState()
            c.scaleBy(x: box.width/100, y: box.height/100)
            draw(c, opening: opening, tile: false)
            c.restoreGState()
            return true
        }
        image.isTemplate = true
        return image
    }
}
