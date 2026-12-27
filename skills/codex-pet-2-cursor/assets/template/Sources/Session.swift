import AppKit
import ApplicationServices
import Observation

@MainActor @Observable
final class Session {
    let art: Artwork
    let playground: CatView
    let desktop: CatView
    let panel: NSPanel
    private let defaults: UserDefaults
    var mode: Mode {
        didSet {
            defaults.set(mode.rawValue, forKey: "mode")
            restart()
        }
    }
    var height: CGFloat {
        didSet {
            guard height != oldValue else { return }
            defaults.set(Double(height), forKey: "height")
            if preview { tick() } else { restart() }
        }
    }
    var sound: Bool {
        didSet {
            defaults.set(sound, forKey: "sound")
            if sound { meow() } else { art.meow.stop() }
        }
    }
    var paused = false {
        didSet { restart() }
    }
    var preview = false {
        didSet { restart() }
    }
    var suspended = false {
        didSet { restart() }
    }
    var inactive = false {
        didSet { restart() }
    }
    private(set) var accessibility = AXIsProcessTrusted()
    private var checkTrustAt = 0.0
    private var cached: Target?
    private var targetAt = 0.0
    private var probe: Task<Void, Never>?
    private var shake = ElsaShake()
    private var startPoint: CGPoint?
    private var dragging = false
    private let volume = OutputVolume()
    private var timer: Timer?
    private var monitor: Any?
    private var chase = Chase()
    private var routine = Routine()
    private var lastTick = 0.0
    private var lastMeow = -10.0
    private var lastMouse: CGPoint?
    private var hover: CGPoint?
    private var screen: NSScreen?
    private var workArea = CGRect.zero
    private var reduced = false
    private var active: Bool { !suspended && !inactive && (!paused || preview) }

    init(art: Artwork, defaults: UserDefaults = .standard) {
        self.art = art
        self.defaults = defaults
        defaults.register(defaults: ["height": 64.0])
        mode = Mode(rawValue: defaults.string(forKey: "mode") ?? "") ?? .pixel
        height = max(36, min(96, defaults.double(forKey: "height")))
        sound = defaults.bool(forKey: "sound")
        desktop = CatView(art: art)
        playground = CatView(art: art, preview: true)
        panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.level = .statusBar
        panel.isMovable = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.contentView = desktop
        panel.setAccessibilityElement(false)
        playground.hover = { [weak self] point in
            self?.hover = point
            self?.wake()
        }
        playground.click = { [weak self] action in self?.play(action) }
        playground.drag = { [weak self] point in
            guard let self else { return }
            if let point {
                hover = point
                if !dragging { dragging = true; play(.yarn) }
            } else if dragging {
                dragging = false
                play(.release)
            }
        }
        volume.changed = { [weak self] value in self?.audioChanged(value) }
    }

    func openAccessibility() {
        // The SDK imports the CFString constant as a nonisolated mutable global in Swift 6.
        accessibility = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        if !accessibility, let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    func refreshTrust() {
        let trusted = AXIsProcessTrusted()
        if trusted != accessibility {
            accessibility = trusted
            cached = nil
            chase.checked = false
            probe?.cancel()
        }
    }

    func audioChanged(_ level: Double) {
        guard active, !preview, !dragging, !chase.tap.active else { return }
        elsaPulse(&routine, .volume, ProcessInfo.processInfo.systemUptime, level)
        if level > 0 { meow() }
        tick()
    }

    func loading(_ began: Bool) {
        guard active, !preview, !dragging, !chase.tap.active else { return }
        let now = ProcessInfo.processInfo.systemUptime
        if began { elsaPulse(&routine, .load, now, 0); tick() }
        else if routine.action == .load { routine.until = max(routine.since + 0.65, now + 0.16) }
    }

    func restart() {
        probe?.cancel()
        cached = nil
        volume.stop()
        shake = ElsaShake()
        startPoint = nil
        dragging = false
        refreshTrust()
        timer?.invalidate()
        timer = nil
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
        if preview || !active { panel.orderOut(nil) }
        guard active else { return }
        if !preview {
            volume.start()
            monitor = NSEvent.addGlobalMonitorForEvents(matching: [
                .mouseMoved, .leftMouseDown, .leftMouseUp, .rightMouseDown, .otherMouseDown, .scrollWheel,
                .leftMouseDragged, .rightMouseDragged, .otherMouseDragged
            ]) { [weak self] event in self?.handle(event) }
        }
        screen = nil
        hover = nil
        chase = Chase()
        lastMouse = nil
        reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        lastTick = ProcessInfo.processInfo.systemUptime
        routine.respond(.paw, at: lastTick)
        tick()
    }

    private func schedule(_ fps: Double) {
        let interval = 1 / fps
        if timer?.timeInterval == interval { return }
        timer?.invalidate()
        let next = Timer(timeInterval: interval, target: self, selector: #selector(tick),
                         userInfo: nil, repeats: true)
        next.tolerance = interval * 0.1
        timer = next
        RunLoop.main.add(next, forMode: .common)
    }

    private func wake() {
        guard active else { return }
        if (timer?.timeInterval ?? 0) > 0.02 { tick() }
    }

    private func meow() {
        let now = ProcessInfo.processInfo.systemUptime
        guard sound, now - lastMeow > 2 else { return }
        lastMeow = now
        art.meow.play()
    }

    func play(_ action: Reaction) {
        guard active, !dragging || action == .yarn else { return }
        probe?.cancel()
        chase.tap.active = false
        let now = ProcessInfo.processInfo.systemUptime
        if action == .up || action == .down {
            elsaPulse(&routine, action, now, 1)
        } else {
            routine.respond(action, at: now)
        }
        if action == .jump || action == .volume || (preview && action == .paw) { meow() }
        tick()
    }

    func handle(_ event: NSEvent) {
        guard active, !preview else { return }
        switch event.type {
        case .leftMouseDown, .leftMouseDragged:
            if event.type == .leftMouseDragged && dragging { wake(); return }
            var point = NSEvent.mouseLocation
            if let p = event.cgEvent?.location, let main = NSScreen.screens.first {
                point = CGPoint(x: p.x, y: main.frame.maxY - p.y)
            }
            if event.type == .leftMouseDragged { update(drag: point); return }
            startPoint = point
            if event.clickCount == 2 && !elsaNearTap(&chase, point.point) { play(.jump); return }
            update(click: point)
        case .leftMouseUp:
            startPoint = nil
            if dragging { dragging = false; play(.release); return }
            elsaRelease(&chase, ProcessInfo.processInfo.systemUptime)
            if chase.tap.active { tick() }
        case .rightMouseDown: play(.right)
        case .otherMouseDown:
            if event.buttonNumber <= 2 { play(.bothPaws) }
        case .scrollWheel:
            let d = abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY) ? event.scrollingDeltaX : event.scrollingDeltaY
            if d != 0 && event.momentumPhase.isEmpty && !dragging { play(d > 0 ? .up : .down) }
        default: wake()
        }
    }

    private func reach(_ point: CGPoint, down: Bool, now: Double) {
        elsaReach(&chase, point.point, workArea.limits, height, mode.cats.count, mode == .real,
                  now, down, reduced)
        routine.respond(at: now)
    }

    private func probeTarget(_ point: CGPoint, down: Bool, now: Double) {
        guard let top = NSScreen.screens.first?.frame.maxY else { return }
        let quartz = CGPoint(x: point.x, y: top - point.y)
        probe?.cancel()
        if down {
            if elsaNearTap(&chase, point.point) || (now - targetAt < 0.8 && cached?.kind != .busy &&
                                                   cached?.frame.contains(quartz) == true) {
                reach(point, down: true, now: now)
                return
            }
            chase.tap.active = false
            routine.respond(.left, at: now)
        }
        // Cross-process AX calls can stall. Never wait for the application under the mouse on the UI thread.
        let trusted = accessibility
        probe = Task { [weak self] in
            guard !Task.isCancelled else { return }
            let target = await Task.detached(priority: .userInitiated) {
                Target.hit(quartz, trusted: trusted)
            }.value
            guard let self, !Task.isCancelled, active, !preview, !dragging else { return }
            let time = ProcessInfo.processInfo.systemUptime
            let current = NSEvent.mouseLocation
            guard time - now < 0.25, hypot(current.x-point.x, current.y-point.y) < 7 else { return }
            cached = target
            targetAt = time
            guard let target else { return }
            if target.kind == .busy {
                if !down { loading(true) }
            } else {
                reach(point, down: down, now: time)
                if down && NSEvent.pressedMouseButtons & 1 == 0 { elsaRelease(&chase, time) }
                tick()
            }
        }
    }

    @objc private func tick() { update() }

    private func update(click: CGPoint? = nil, drag: CGPoint? = nil) {
        guard active else { return }
        let now = ProcessInfo.processInfo.systemUptime
        if now >= checkTrustAt { refreshTrust(); checkTrustAt = now + 2 }
        let dt = now - lastTick
        lastTick = now
        let view = preview ? playground : desktop
        let cats = mode.cats
        let h = preview ? height * 0.5 + 28 : height
        let width = Chase.span(height: h, count: cats.count)
        let pointer: CGPoint
        let origin: CGPoint
        if preview {
            guard view.bounds.width > width else { schedule(30); return }
            let ground = view.bounds.height * 0.14 - h * 0.04 - 1
            let x = hover?.x ?? view.bounds.midX
            let limit = width / 2 + 14
            let target = CGPoint(x: min(max(x, limit), view.bounds.width - limit), y: ground + h / 2)
            pointer = hover ?? CGPoint(x: target.x, y: target.y + h / 2)
            if dragging { routine.until = now + 0.2 }
            chase.move(to: target, height: h, dt: dt, reduced: reduced)
            origin = .zero
        } else {
            pointer = click ?? drag ?? NSEvent.mouseLocation
            if screen?.frame.contains(pointer) != true {
                let screens = NSScreen.screens
                guard let current = screens.first(where: { $0.frame.contains(pointer) })
                    ?? screens.first(where: { $0.frame.insetBy(dx: -1, dy: -1).contains(pointer) })
                    ?? NSScreen.main else { schedule(4); return }
                if current != screen {
                    screen = current
                    workArea = current.visibleFrame
                    chase = Chase()
                    shake = ElsaShake()
                    cached = nil
                    probe?.cancel()
                }
            }
            let down = click != nil || drag != nil || NSEvent.pressedMouseButtons & 1 != 0
            if !down {
                startPoint = nil
                elsaRelease(&chase, now)
                if dragging { dragging = false; routine.respond(.release, at: now) }
            }
            if down, let startPoint, hypot(pointer.x - startPoint.x, pointer.y - startPoint.y) >= 6 {
                if !dragging {
                    probe?.cancel()
                    cached = nil
                    chase.tap.active = false
                    dragging = true
                    routine.respond(.yarn, at: now)
                }
            }
            let motion = elsaShakeStep(&shake, pointer.point, now, down || dragging)
            if dragging {
                routine.until = now + 0.2
            } else if motion != .none {
                probe?.cancel()
                chase.tap.active = false
                routine.respond(motion, at: now)
            } else if click != nil {
                probeTarget(pointer, down: true, now: now)
            } else if !down && (routine.until < now || routine.action == .none || routine.action == .load
                               || routine.action == .paw || routine.action == .wake) {
                let refresh = cached?.kind == .busy && now - targetAt > 0.65
                if refresh || elsaProbeTarget(&chase, pointer.point) {
                    if refresh { targetAt = now }
                    probeTarget(pointer, down: false, now: now)
                }
            }
            if !elsaTouchStep(&chase, pointer.point, now, h, reduced) {
                chase.follow(pointer, in: workArea, height: h, count: cats.count, dt: dt, reduced: reduced)
            }
            let center = chase.center!
            let margin = h * (dragging ? 2.1 : 0.29) + 3
            let bottom = h * (dragging ? 2.1 : 0.12) + 3
            let scale = screen?.backingScaleFactor ?? 1
            let frame = CGRect(x: ((center.x - width / 2 - margin) * scale).rounded()/scale,
                               y: ((center.y - h / 2 - bottom) * scale).rounded()/scale,
                               width: ceil(width + 2 * margin), height: ceil(h * (dragging ? 5.2 : 1.58) + 8))
            if panel.frame.size != frame.size {
                panel.setFrame(frame, display: false)
            } else if panel.frame.origin != frame.origin {
                panel.setFrameOrigin(frame.origin)
            }
            // Keep image coordinates fixed while the WindowServer moves the panel.
            origin = chase.tap.active ? panel.frame.origin :
                CGPoint(x: center.x - width / 2 - margin, y: center.y - h / 2 - bottom)
        }
        if let lastMouse, hypot(pointer.x - lastMouse.x, pointer.y - lastMouse.y) >= 1.5 {
            routine.moved(at: now)
            self.lastMouse = pointer
        } else if lastMouse == nil {
            lastMouse = pointer
        }
        if preview && routine.action == .yarn && !dragging && now < routine.until {
            let t = now - routine.since
            let toy = CGPoint(x: view.bounds.midX + 102 * cos(t*2.6), y: 46 + 22 * sin(t*5))
            view.display(cats, height: h, chase: chase, routine: routine, at: now, pointer: toy, reduced: reduced)
        } else {
            view.display(cats, height: h, chase: chase, routine: routine, at: now,
                     pointer: pointer, origin: origin, reduced: reduced)
        }
        if !preview && !panel.isVisible { panel.orderFrontRegardless() }
        let moving = chase.chasing || now < max(routine.until + 0.1, routine.since + 0.6)
        let fps = reduced ? 30 : Double(min(120, max(60, screen?.maximumFramesPerSecond ?? 60)))
        schedule(moving ? fps : (routine.resting(at: now) ? 8 : 15))
    }
}
