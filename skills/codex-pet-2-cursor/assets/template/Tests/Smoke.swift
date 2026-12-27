import ApplicationServices
import SwiftUI

@main @MainActor
struct Smoke {
    static func main() throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.finishLaunching()
        if CommandLine.arguments.contains("--fixture") {
            try fixture()
            return
        }
        let suite = "ElsaCursor.tests." + UUID().uuidString
        let prefs = UserDefaults(suiteName: suite)!
        defer { prefs.removePersistentDomain(forName: suite) }
        let art = try Artwork(resources: URL(fileURLWithPath: "dist/Elsa Cursor.app/Contents/Resources"))
        let session = Session(art: art, defaults: prefs)
        precondition(session.mode == .pixel && session.height == 64 && !session.sound)
        precondition(session.panel.ignoresMouseEvents && !session.panel.canBecomeKey)
        precondition(session.panel.collectionBehavior.contains([.canJoinAllSpaces, .fullScreenAuxiliary]))
        session.suspended = false
        precondition(session.panel.isVisible)
        // Feed the handler locally. No system mouse movement or clicks are posted.
        for (kind, clicks, row) in [(NSEvent.EventType.leftMouseDown, 1, 16), (.leftMouseDown, 2, 4),
                                    (.rightMouseDown, 1, 16), (.otherMouseDown, 1, 12)] {
            let event = NSEvent.mouseEvent(with: kind, location: NSEvent.mouseLocation, modifierFlags: [], timestamp: 0,
                                           windowNumber: 0, context: nil, eventNumber: 0, clickCount: clicks, pressure: 1)!
            session.handle(event)
            precondition(session.desktop.actors.first?.pose.row == row)
        }
        for direction: Int32 in [1, -1] {
            let wheel = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1,
                                wheel1: direction, wheel2: 0, wheel3: 0)!
            session.handle(NSEvent(cgEvent: wheel)!)
            let pose = session.desktop.actors[0].pose
            precondition(pose.row == 14 || pose.row == (direction > 0 ? 9 : 10))
            if pose.row == 14 { precondition(pose.mirrored == (direction > 0)) }
        }
        session.loading(true)
        precondition(session.desktop.actors[0].pose.accent == .load)
        session.loading(false)
        session.audioChanged(0.34)
        precondition(session.desktop.actors[0].pose.accent == .voice && session.desktop.actors[0].pose.level == 0.34)
        session.audioChanged(0)
        precondition(session.desktop.actors[0].pose.level == 0)
        for (type, x) in [(CGEventType.leftMouseDown, 210), (.leftMouseDragged, 212),
                          (.leftMouseDragged, 248), (.leftMouseUp, 248)] {
            let event = CGEvent(mouseEventSource: nil, mouseType: type,
                                mouseCursorPosition: CGPoint(x: x, y: 410), mouseButton: .left)!
            session.handle(NSEvent(cgEvent: event)!)
            let dragging = type == .leftMouseDragged && x == 248
            precondition((session.desktop.actors[0].pose.accent == .yarn) == dragging)
        }
        session.paused = true
        precondition(!session.panel.isVisible)
        session.paused = false
        precondition(session.panel.isVisible)
        session.suspended = true
        precondition(!session.panel.isVisible)
        session.inactive = true
        session.suspended = false
        precondition(!session.panel.isVisible)
        session.inactive = false
        precondition(session.panel.isVisible)
        session.suspended = true
        print("PASS non-activating overlay, mouse events, pause, suspend and wake during inactive session")

        checkMenuPosition(session)
        let host = NSHostingView(rootView: Controls(session: session))
        let window = NSWindow(contentRect: CGRect(origin: .zero, size: host.fittingSize),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = host
        session.preview = true
        session.suspended = false
        for mode in Mode.allCases {
            window.appearance = NSAppearance(named: mode == .real ? .darkAqua : .aqua)
            session.mode = mode
            session.height = mode == .both ? 96 : 64
            session.play(mode == .both ? .jump : .paw)
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.23))
            precondition(!session.panel.isVisible && session.playground.actors.map(\.cat) == mode.cats)
            host.layoutSubtreeIfNeeded()
            let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
            host.cacheDisplay(in: host.bounds, to: rep)
            let url = URL(fileURLWithPath: ".build/menu-\(mode.rawValue).png")
            try rep.representation(using: .png, properties: [:])!.write(to: url)
        }
        session.preview = false
        precondition(session.panel.isVisible && session.desktop.actors.count == 2)
        session.suspended = true
        let reopened = Session(art: art, defaults: prefs)
        precondition(reopened.mode == .both && reopened.height == 96 && !reopened.sound)
        print("PASS all three modes, offscreen controls, desktop return and preference reload")

        let target = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 320, height: 200),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable],
                              backing: .buffered, defer: false)
        for toolbar in [false, true] {
            if toolbar { target.toolbar = NSToolbar(identifier: "Test") }
            for (kind, expected): (NSWindow.ButtonType, Target.Kind) in [
                (.closeButton, .close), (.miniaturizeButton, .minimize), (.zoomButton, .zoom)] {
                let b = target.standardWindowButton(kind)!
                let r = target.convertToScreen(b.convert(b.bounds, to: nil))
                let p = CGPoint(x: r.midX - target.frame.minX, y: target.frame.maxY - r.midY)
                let frame = CGRect(origin: .zero, size: target.frame.size)
                precondition(Target.trafficLight(at: p, in: frame)?.kind == expected)
            }
        }
        for role in ["AXButton", "AXRadioButton", "AXSwitch", "AXCheckBox", "AXMenuButton",
                     "AXMenuBarItem", "AXMenuItem", "AXTab", "AXDisclosureTriangle", "AXPopUpButton",
                     "AXLink", "AXIncrementor", "AXToolbarButton", "AXColorWell"] {
            precondition(Target.classify(role: role, subrole: "") == .button)
            precondition(Target.classify(role: role, subrole: "", enabled: false) == nil)
        }
        precondition(Target.classify(role: "AXGroup", subrole: "", actions: ["AXPress"]) == .button)
        precondition(Target.classify(role: "AXGroup", subrole: "", busy: true) == .busy)
        precondition(Target.classify(role: "AXTextField", subrole: "", actions: ["AXShowMenu"]) == nil)
        precondition(Target.classify(role: "AXButton", subrole: "AXFullScreenButton") == .zoom)
        print("PASS standard and toolbar traffic lights, AX roles, custom press actions and busy states")
        try fixture()
        try checkAccessibility()
    }

    static func checkMenuPosition(_ session: Session) {
        let anchor = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                             backing: .buffered, defer: false)
        anchor.level = .statusBar
        anchor.alphaValue = 0
        anchor.ignoresMouseEvents = true
        anchor.orderFrontRegardless()
        defer { anchor.orderOut(nil) }
        let popover = NSPopover()
        popover.animates = false
        popover.contentViewController = Controls(session: session).makePopoverController()
        let button = anchor.contentView!
        for screen in NSScreen.screens {
            let area = screen.visibleFrame
            let top = min(area.maxY, screen.frame.maxY - NSStatusBar.system.thickness)
            var first: CGRect?
            for x in [area.midX, area.minX + 22, area.maxX - 22, area.midX] {
                anchor.setFrame(CGRect(x: x - 19, y: top, width: 38, height: screen.frame.maxY - top), display: false)
                popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
                let frame = popover.contentViewController!.view.window!.frame
                precondition(area.contains(frame) && frame.maxY <= top + 1, "Menu outside display: \(frame) in \(area)")
                precondition(top - frame.maxY < 24 && frame.minX <= x && frame.maxX >= x)
                if x == area.midX {
                    precondition(abs(frame.midX - x) < 2 && (first == nil || frame == first))
                    first = frame
                }
                popover.close()
            }
        }
        print("PASS initial and repeated menu placement at both edges and center on \(NSScreen.screens.count) displays")
    }

    // The child owns the only window we inspect. It cannot become key and receives no posted input.
    static func fixture() throws {
        let panel = NSPanel(contentRect: CGRect(x: 150, y: 180, width: 270, height: 294),
                            styleMask: [.titled, .nonactivatingPanel, .resizable, .closable, .miniaturizable],
                            backing: .buffered, defer: false)
        panel.hidesOnDeactivate = false
        panel.title = "Cursor test"
        let disabled = NSButton(title: "Disabled", target: nil, action: nil)
        disabled.isEnabled = false
        let combo = NSPopUpButton()
        combo.addItem(withTitle: "Example")
        let views: [NSView] = [NSButton(title: "Button", target: nil, action: nil),
            NSButton(checkboxWithTitle: "Check", target: nil, action: nil),
            NSButton(radioButtonWithTitle: "Radio", target: nil, action: nil), combo, NSSwitch(),
            NSSegmentedControl(labels: ["A", "B", "C"], trackingMode: .selectOne, target: nil, action: nil), disabled]
        for (i, view) in views.enumerated() {
            view.frame = CGRect(x: 18, y: 10 + 40 * i, width: 190, height: 30)
            panel.contentView?.addSubview(view)
        }
        let lights = [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton].map { panel.standardWindowButton($0)! }
        let points = (lights + views).enumerated().map { i, view in
            let rect = view.accessibilityFrame()
            let hit = panel.accessibilityHitTest(CGPoint(x: rect.midX, y: rect.midY)) as! NSAccessibilityProtocol
            let kind = Target.classify(role: hit.accessibilityRole()?.rawValue ?? "",
                subrole: hit.accessibilitySubrole()?.rawValue ?? "", enabled: hit.isAccessibilityEnabled())
            precondition(kind == expected[i], "NSAccessibility hit \(i) was \(String(describing: kind))")
            return CGPoint(x: rect.midX, y: NSScreen.screens[0].frame.maxY - rect.midY)
        }
        guard CommandLine.arguments.contains("--fixture") else {
            print("PASS AppKit accessibility hit tests on close, minimize, zoom, push, checkbox, radio, pop-up, switch, segment and disabled controls")
            return
        }
        panel.level = .floating
        panel.alphaValue = 0.04
        panel.orderFrontRegardless()
        let positions = try JSONEncoder().encode(points)
        // Let WindowServer publish the panel before the first cross-process hit test.
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(80)) {
            FileHandle.standardOutput.write(positions)
            DispatchQueue.main.asyncAfter(deadline: .now() + 6) { NSApp.terminate(nil) }
        }
        withExtendedLifetime(panel) { NSApp.run() }
    }

    static let expected: [Target.Kind?] = [.close, .minimize, .zoom, .button, .button, .button, .button, .button, .button, nil]

    static func checkAccessibility() throws {
        guard AXIsProcessTrusted() else { print("SKIP live AX fixture without Accessibility permission"); return }
        let session = CGSessionCopyCurrentDictionary() as? [String: Any]
        guard CGDisplayIsAsleep(CGMainDisplayID()) == 0, session?["CGSSessionScreenIsLocked"] as? Bool != true else {
            print("SKIP cross-process AX while locked or asleep")
            return
        }
        let fixture = Process()
        let pipe = Pipe()
        fixture.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
        fixture.arguments = ["--fixture"]
        fixture.standardOutput = pipe
        try fixture.run()
        defer { if fixture.isRunning { fixture.terminate() }; fixture.waitUntilExit() }
        let points = try JSONDecoder().decode([CGPoint].self, from: pipe.fileHandleForReading.availableData)
        let app = AXUIElementCreateApplication(fixture.processIdentifier)
        precondition(points.count == expected.count)
        for (i, point) in points.enumerated() {
            var node: AXUIElement?
            let result = AXUIElementCopyElementAtPosition(app, Float(point.x), Float(point.y), &node)
            guard result == .success, let node else { fatalError("AX hit \(i) failed: \(result.rawValue)") }
            let target = Target.resolve(node, at: point)
            precondition(target?.kind == expected[i], "AX hit \(i) at \(point) was \(String(describing: target))")
        }
        print("PASS cross-process AX hit tests on the same 10 controls")
    }
}
