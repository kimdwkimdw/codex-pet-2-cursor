import AppKit
import SwiftUI

@main @MainActor
final class App: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private let popover = NSPopover()
    private var status: NSStatusItem!
    private var session: Session!

    static func main() {
        let app = NSApplication.shared
        let delegate = App()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        do {
            session = try Session(art: Artwork(resources: Bundle.main.resourceURL!))
        } catch {
            NSAlert(error: error).runModal()
            NSApp.terminate(nil)
            return
        }
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = status.button {
            button.target = self
            button.action = #selector(toggle)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        updateIcon()
        popover.contentViewController = Controls(session: session).makePopoverController()
        popover.behavior = .transient
        popover.delegate = self
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.willLaunchApplicationNotification, NSWorkspace.didLaunchApplicationNotification] {
            workspace.addObserver(self, selector: #selector(launchChanged), name: name, object: nil)
        }
        for name in [NSWorkspace.screensDidSleepNotification, NSWorkspace.screensDidWakeNotification] {
            workspace.addObserver(self, selector: #selector(displayChanged), name: name, object: nil)
        }
        for name in [NSWorkspace.sessionDidResignActiveNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            workspace.addObserver(self, selector: #selector(sessionChanged), name: name, object: nil)
        }
        workspace.addObserver(self, selector: #selector(refresh),
                              name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
        workspace.addObserver(self, selector: #selector(refresh),
                              name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(refresh),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        session.suspended = CGDisplayIsAsleep(CGMainDisplayID()) != 0
    }

    @objc private func displayChanged(_ note: Notification) {
        session.suspended = note.name == NSWorkspace.screensDidSleepNotification
    }

    @objc private func sessionChanged(_ note: Notification) {
        session.inactive = note.name == NSWorkspace.sessionDidResignActiveNotification
    }

    @objc private func refresh() { session.restart() }

    @objc private func launchChanged(_ note: Notification) {
        guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              app.activationPolicy == .regular else { return }
        session.loading(note.name == NSWorkspace.willLaunchApplicationNotification)
    }

    private func updateIcon() {
        let name = session.paused ? "cat" : "cat.fill"
        let icon = NSImage(systemSymbolName: name, accessibilityDescription: "Elsa Cursor")
        icon?.isTemplate = true
        status.button?.image = icon
        status.button?.toolTip = "Elsa Cursor · 우클릭으로 " + (session.paused ? "다시 시작" : "일시 정지")
    }

    @objc private func toggle() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            session.paused.toggle()
            updateIcon()
        } else if popover.isShown {
            popover.performClose(nil)
        } else if let button = status.button {
            session.preview = true
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    func popoverDidClose(_ notification: Notification) {
        session.preview = false
        updateIcon()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !popover.isShown { toggle() }
        return true
    }
}
