import AppKit
import QuartzCore

enum Setting: String, CaseIterable {
    case interval = "Every", level = "Eye level", height = "Strip height", brightness = "Opacity"
    var spec: (min: Int, max: Int, initial: Int) {
        switch self {
        case .interval: return (2, 120, 5)
        case .level: return (0, 100, 40)
        case .height: return (2, 30, 10)
        case .brightness: return (1, 100, 16)
        }
    }
    var value: Int {
        let saved = UserDefaults.standard.object(forKey: rawValue) as? Int ?? spec.initial
        return min(spec.max, max(spec.min, saved))
    }
}

func band(_ screen: CGRect, level: Double, height: Int) -> CGRect {
    let h = screen.height * CGFloat(height) / 100
    let y = screen.maxY - screen.height * CGFloat(level) / 100 - h / 2
    return CGRect(x: screen.minX, y: max(screen.minY, min(screen.maxY - h, y)),
                  width: screen.width, height: h).integral
}

final class Sweep {
    private let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                                backing: .buffered, defer: true)
    private let glow = CAGradientLayer()
    private var end: DispatchWorkItem?

    init() {
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .stationary]
        panel.animationBehavior = .none
        let view = NSView()
        view.wantsLayer = true
        view.layer?.masksToBounds = true
        view.layer?.addSublayer(glow)
        panel.contentView = view
        glow.startPoint = CGPoint(x: 0, y: 0.5)
        glow.endPoint = CGPoint(x: 1, y: 0.5)
        let feather = CAGradientLayer()
        feather.colors = [0.0, 1, 1, 0].map { NSColor(srgbRed: 0.42, green: 0.78, blue: 1, alpha: $0).cgColor }
        feather.locations = [0, 0.22, 0.78, 1]
        glow.mask = feather
    }

    func hide() {
        end?.cancel()
        glow.removeAllAnimations()
        panel.orderOut(nil)
    }

    func show(on screen: NSScreen) {
        end?.cancel()
        let rect = band(screen.frame, level: savedLevel, height: Setting.height.value)
        panel.setFrame(rect, display: true)
        let still = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let width = rect.width * (still ? 1 : 0.32)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        glow.colors = [0.0, 0.35, 1, 0.35, 0].map { stripColor.withAlphaComponent($0).cgColor }
        glow.bounds = CGRect(x: 0, y: 0, width: width, height: rect.height)
        glow.mask?.frame = glow.bounds
        glow.position = CGPoint(x: still ? rect.width / 2 : -width / 2, y: rect.height / 2)
        glow.opacity = still ? 0 : Float(Setting.brightness.value) / 100
        let motion = CABasicAnimation(keyPath: still ? "opacity" : "position.x")
        motion.fromValue = still ? 0 : -width / 2
        motion.toValue = still ? CGFloat(Setting.brightness.value) / 100 : rect.width + width / 2
        motion.autoreverses = still
        motion.duration = still ? 0.4 : 0.85
        glow.add(motion, forKey: "cue")
        CATransaction.commit()
        panel.orderFrontRegardless()
        let finish = DispatchWorkItem { [weak self] in self?.hide() }
        end = finish
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.95, execute: finish)
    }
}

final class Blink: NSObject, NSApplicationDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    let popover = NSPopover()
    let sweep = Sweep()
    var timer: Timer?
    let icon = NSImageView()
    let eyes = Eye.frames.map { Eye.image($0.1) }
    var generation = 0

    func displayEye(_ index: Int) {
        item.button?.image = eyes[index]
        icon.image = eyes[index]
    }

    func remind(on screen: NSScreen) {
        sweep.show(on: screen)
        guard !paused, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        generation += 1
        let current = generation
        for (index, frame) in Eye.frames.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(300 + frame.0)) { [weak self] in
                guard let self, self.generation == current else { return }
                self.displayEye(index)
            }
        }
    }

    let toggle = NSSwitch()
    let status = label("", 12, .regular, .secondaryLabelColor)
    let details = label("", 12, .regular, .secondaryLabelColor)
    let chip = NSView()
    let delay = label("")
    var editor: Editor?
    var paused: Bool { defaults.bool(forKey: "paused") }

    func applicationDidFinishLaunching(_ notification: Notification) {
        item.button?.target = self
        item.button?.action = #selector(openControls)
        toggle.state = paused ? .off : .on
        toggle.target = self
        toggle.action = #selector(changeState)
        toggle.setAccessibilityLabel("Blink reminders")
        let view = NSView(frame: NSRect(x: 0, y: 0, width: 320, height: 237))
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.contentTintColor = .labelColor
        view.place(icon, 18, 188, 32, 32)
        view.place(label("Blink", 17, .semibold), 60, 200, 150, 23)
        view.place(status, 60, 182, 165, 18)
        view.place(toggle, 246, 190, 56, 26)
        for y in [171, 98] {
            let line = NSBox()
            line.boxType = .separator
            view.place(line, 20, CGFloat(y), 280, 1)
        }
        view.place(label("Reminder interval", 13, .medium), 20, 137, 167, 20)
        delay.alignment = .right
        delay.font = .monospacedDigitSystemFont(ofSize: 13, weight: .regular)
        view.place(delay, 190, 137, 110, 20)
        let slider = NSSlider(value: Double(Setting.interval.value), minValue: 2, maxValue: 120,
                              target: self, action: #selector(adjust))
        slider.setAccessibilityLabel("Seconds between reminders")
        view.place(slider, 18, 109, 284, 24)
        chip.wantsLayer = true
        chip.layer?.cornerRadius = 6
        chip.layer?.borderWidth = 0.5
        chip.layer?.borderColor = NSColor.gray.withAlphaComponent(0.5).cgColor
        view.place(chip, 20, 67, 26, 12)
        view.place(details, 55, 63, 245, 20)
        let edit = NSButton(title: "Edit Strip…", target: self, action: #selector(editStrip))
        edit.keyEquivalent = "\r"
        view.place(edit, 191, 14, 111, 34)
        let preview = NSButton(title: "Preview", target: self, action: #selector(testCue))
        view.place(preview, 87, 14, 94, 34)
        let quit = NSButton(title: "Quit", target: NSApp, action: #selector(NSApplication.terminate(_:)))
        quit.isBordered = false
        quit.contentTintColor = .secondaryLabelColor
        view.place(quit, 12, 14, 45, 34)
        let controller = NSViewController()
        controller.view = view
        popover.contentViewController = controller
        popover.contentSize = view.frame.size
        popover.behavior = .transient
        NotificationCenter.default.addObserver(self, selector: #selector(displayChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        schedule()
    }

    @objc func displayChanged() {
        if let e = editor, !NSScreen.screens.contains(where: { $0.frame == e.frame }) { e.cancel() }
    }

    @objc func editStrip() {
        guard let screen = popover.contentViewController?.view.window?.screen ?? NSScreen.main else { return }
        popover.close()
        sweep.hide()
        timer?.invalidate()
        editor = Editor(screen: screen) { [weak self] saved in
            self?.editor = nil
            self?.schedule()
            if saved { self?.remind(on: screen) }
        }
        editor?.makeKeyAndOrderFront(nil)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !popover.isShown { openControls() }
        return true
    }

    @objc func openControls() {
        if let editor { editor.makeKeyAndOrderFront(nil); return }
        guard let button = item.button else { return }
        if popover.isShown { popover.performClose(nil); return }
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    @objc func adjust(_ slider: NSSlider) {
        defaults.set(Int(slider.doubleValue.rounded()), forKey: Setting.interval.rawValue)
        schedule()
    }

    @objc func changeState() {
        UserDefaults.standard.set(toggle.state == .off, forKey: "paused")
        sweep.hide()
        schedule()
    }

    @objc func testCue() {
        popover.close()
        schedule()
        if let screen = popover.contentViewController?.view.window?.screen ?? NSScreen.main {
            remind(on: screen)
        }
    }

    func schedule() {
        status.stringValue = paused ? "Reminders paused" : "Reminders on"
        delay.stringValue = "\(Setting.interval.value) seconds"
        chip.layer?.backgroundColor = stripColor.cgColor
        details.stringValue = "\(Setting.height.value)% height   ·   \(Setting.brightness.value)% opacity"
        timer?.invalidate()
        timer = nil
        generation += 1
        displayEye(paused ? 4 : 0)
        item.button?.setAccessibilityLabel(paused ? "Blink paused" : "Blink")
        item.button?.toolTip = paused ? "Blink — paused" : "Blink — every \(Setting.interval.value) seconds"
        guard !paused else { return }
        let next = Timer(timeInterval: Double(Setting.interval.value), repeats: true) { [weak self] _ in
            if let screen = NSScreen.main { self?.remind(on: screen) }
        }
        next.fireDate = Date(timeIntervalSinceNow: Double(Setting.interval.value))
        next.tolerance = 0.1
        RunLoop.main.add(next, forMode: .common)
        timer = next
    }
}

let app = NSApplication.shared
let delegate = Blink()
app.delegate = delegate
app.run()
