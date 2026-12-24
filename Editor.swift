import AppKit

let defaults = UserDefaults.standard
var savedLevel: Double { defaults.object(forKey: Setting.level.rawValue) as? Double ?? 40 }
var stripColor: NSColor {
    let rgb = defaults.array(forKey: "rgb") as? [Double] ?? []
    guard rgb.count == 3 else { return NSColor(srgbRed: 0.42, green: 0.78, blue: 1, alpha: 1) }
    return NSColor(srgbRed: rgb[0], green: rgb[1], blue: rgb[2], alpha: 1)
}

func label(_ text: String, _ size: CGFloat = 13, _ weight: NSFont.Weight = .regular,
           _ color: NSColor = .labelColor) -> NSTextField {
    let field = NSTextField(labelWithString: text)
    field.font = .systemFont(ofSize: size, weight: weight)
    field.textColor = color
    field.lineBreakMode = .byTruncatingTail
    return field
}

extension NSView {
    func place(_ child: NSView, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) {
        child.frame = NSRect(x: x, y: y, width: w, height: h)
        addSubview(child)
    }
}

// Store endpoints as percentages measured upward from the bottom of the screen.
struct Placement {
    enum Part { case top, bottom, body }
    var low: Double
    var high: Double
    var height: Int { Int((high - low).rounded()) }
    var level: Double { 100 - (high + low) / 2 }

    init(level: Double, height: Int) {
        let size = Double(height)
        low = max(0, min(100 - size, 100 - level - size / 2))
        high = low + size
    }

    func moving(_ part: Part, by delta: Double) -> Placement {
        var result = self
        switch part {
        case .top: result.high = low + min(floor(100 - low + 1e-8), 30, max(2, Double(height) + delta.rounded()))
        case .bottom: result.low = high - min(floor(high + 1e-8), 30, max(2, Double(height) - delta.rounded()))
        case .body:
            result.low = max(0, min(100 - Double(height), low + delta))
            result.high = result.low + Double(height)
        }
        return result
    }
}

final class Editor: NSPanel {
    override var canBecomeKey: Bool { true }
    let canvas = Canvas()
    let complete: (Bool) -> Void

    init(screen: NSScreen, complete: @escaping (Bool) -> Void) {
        self.complete = complete
        super.init(contentRect: screen.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .floating
        collectionBehavior = [.fullScreenAuxiliary, .moveToActiveSpace]
        animationBehavior = .none
        canvas.frame = CGRect(origin: .zero, size: screen.frame.size)
        contentView = canvas
        canvas.setup()
        makeFirstResponder(canvas)
    }

    override func cancelOperation(_ sender: Any?) { cancel() }
    @objc func cancel() { finish(false) }
    @objc func save() { finish(true) }
    private func finish(_ save: Bool) {
        if save {
            let p = canvas.placement
            defaults.set(p.height, forKey: Setting.height.rawValue)
            defaults.set(p.level, forKey: Setting.level.rawValue)
            defaults.set(canvas.opacity, forKey: Setting.brightness.rawValue)
            let rgb = canvas.tint
            defaults.set([Double(rgb.redComponent), Double(rgb.greenComponent), Double(rgb.blueComponent)], forKey: "rgb")
        }
        if NSColorPanel.sharedColorPanelExists {
            canvas.well.deactivate()
            NSColorPanel.shared.orderOut(nil)
        }
        orderOut(nil)
        complete(save)
    }
}

final class SpectrumWell: NSColorWell {
    override func mouseDown(with event: NSEvent) { openSpectrum() }
    override func performClick(_ sender: Any?) { openSpectrum() }
    private func openSpectrum() {
        let panel = NSColorPanel.shared
        activate(true)
        panel.showsAlpha = false
        if let frame = window?.screen?.visibleFrame {
            panel.setFrameTopLeftPoint(NSPoint(x: frame.maxX - panel.frame.width - 24, y: frame.maxY - 24))
        }
        panel.level = .modalPanel
        panel.makeKeyAndOrderFront(nil)
    }
}

final class Canvas: NSView {
    var placement = Placement(level: savedLevel, height: Setting.height.value)
    var opacity = Setting.brightness.value
    var tint = stripColor
    let palette = NSVisualEffectView()
    let well = SpectrumWell()
    let metrics = label("", 12, .medium, .secondaryLabelColor)
    let value = label("")
    var drag: (part: Placement.Part, y: CGFloat, start: Placement)?
    var strip: CGRect { band(bounds, level: placement.level, height: placement.height) }
    override var acceptsFirstResponder: Bool { true }

    func setup() {
        palette.material = .popover
        palette.state = .active
        palette.wantsLayer = true
        palette.layer?.cornerRadius = 19
        palette.layer?.cornerCurve = .continuous
        palette.layer?.borderWidth = 0.5
        palette.layer?.borderColor = NSColor.gray.withAlphaComponent(0.5).cgColor
        place(palette, 0, 0, 424, 162)
        palette.place(label("Edit Strip", 15, .semibold), 18, 122, 100, 23)
        metrics.alignment = .right
        palette.place(metrics, 120, 124, 286, 18)
        palette.place(label("Drag the strip to move it or either edge to resize it.", 13), 18, 97, 390, 20)
        palette.place(label("Color"), 18, 62, 42, 20)
        well.colorWellStyle = .minimal
        if #available(macOS 14, *) { well.supportsAlpha = false }
        well.color = tint
        well.target = self
        well.action = #selector(recolor)
        well.setAccessibilityLabel("Strip color")
        well.toolTip = "Choose a color from the spectrum or enter RGB values"
        NSColorPanel.shared.showsAlpha = false
        NSColorPanel.shared.mode = .wheel
        palette.place(well, 64, 56, 34, 32)
        palette.place(label("Opacity"), 118, 62, 58, 20)
        let slider = NSSlider(value: Double(opacity), minValue: 1, maxValue: 100, target: self, action: #selector(fade))
        slider.setAccessibilityLabel("Strip opacity")
        palette.place(slider, 177, 60, 175, 24)
        value.alignment = .right
        value.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        palette.place(value, 354, 62, 52, 20)
        let cancel = NSButton(title: "Cancel", target: window, action: #selector(Editor.cancel))
        let done = NSButton(title: "Done", target: window, action: #selector(Editor.save))
        done.keyEquivalent = "\r"
        cancel.keyEquivalent = "\u{1b}"
        palette.place(cancel, 216, 10, 90, 34)
        palette.place(done, 316, 10, 94, 34)
        let reset = NSButton(title: "Reset", target: self, action: #selector(resetStrip))
        palette.place(reset, 12, 10, 78, 34)
        slider.identifier = .init("opacity")
        refresh()
    }

    @objc func resetStrip() {
        placement = Placement(level: 40, height: 10)
        opacity = 16
        tint = NSColor(srgbRed: 0.42, green: 0.78, blue: 1, alpha: 1)
        well.color = tint
        palette.subviews.compactMap { $0 as? NSSlider }.first?.integerValue = opacity
        refresh()
    }

    @objc func recolor() {
        if let rgb = well.color.usingColorSpace(.sRGB) { tint = rgb.withAlphaComponent(1) }
        needsDisplay = true
    }
    @objc func fade(_ sender: NSSlider) {
        opacity = Int(sender.doubleValue.rounded())
        refresh()
    }
    func refresh() {
        metrics.stringValue = "\(placement.height)% height   ·   \(Int(placement.level.rounded()))% from top"
        value.stringValue = "\(opacity)%"
        let below = strip.minY - palette.frame.height - 28
        let above = strip.maxY + 28
        let y = below > 46 ? below : above
        palette.setFrameOrigin(CGPoint(x: (bounds.width - palette.frame.width)/2, y: y))
        needsDisplay = true
        window?.invalidateCursorRects(for: self)
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.clear.setFill()
        bounds.fill(using: .copy)
        let r = strip
        tint.withAlphaComponent(CGFloat(opacity)/100).setFill()
        r.fill()
        for y in [r.maxY, r.minY] {
            NSColor.black.withAlphaComponent(0.45).setFill()
            NSRect(x: 0, y: y-1.5, width: bounds.width, height: 3).fill()
            NSColor.white.setFill()
            NSRect(x: 0, y: y-0.5, width: bounds.width, height: 1).fill()
            let grip = NSBezierPath(roundedRect: NSRect(x: r.midX-30, y: y-4, width: 60, height: 8), xRadius: 4, yRadius: 4)
            grip.fill()
            NSColor.black.withAlphaComponent(0.55).setStroke()
            grip.stroke()
        }
    }
    var edge: CGFloat { min(10, strip.height/4) }
    override func resetCursorRects() {
        let r = strip
        addCursorRect(r.insetBy(dx: 0, dy: edge), cursor: .openHand)
        for y in [r.minY, r.maxY] {
            addCursorRect(CGRect(x: 0, y: y-edge, width: r.width, height: 2*edge), cursor: .resizeUpDown)
        }
    }
    override func mouseDown(with event: NSEvent) {
        let y = event.locationInWindow.y
        guard y >= strip.minY-edge && y <= strip.maxY+edge else { return }
        let part: Placement.Part = y >= strip.maxY-edge ? .top : y <= strip.minY+edge ? .bottom : .body
        drag = (part, y, placement)
        window?.makeFirstResponder(self)
    }
    override func mouseDragged(with event: NSEvent) {
        guard let d = drag else { return }
        placement = d.start.moving(d.part, by: (event.locationInWindow.y - d.y)*100/bounds.height)
        refresh()
    }
    override func mouseUp(with event: NSEvent) { drag = nil }
    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 53: (window as? Editor)?.cancel()
        case 36: (window as? Editor)?.save()
        case 125, 126:
            placement = placement.moving(event.modifierFlags.contains(.shift) ? .top : .body,
                                         by: event.keyCode == 126 ? 1 : -1)
            refresh()
        default: super.keyDown(with: event)
        }
    }
}
