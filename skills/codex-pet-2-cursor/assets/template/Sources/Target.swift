import AppKit
import ApplicationServices

/// A short-lived hit test result, in global top-left Quartz coordinates.
struct Target: Sendable {
    enum Kind: Equatable, Sendable { case close, minimize, zoom, button, busy }
    let kind: Kind
    let frame: CGRect

    static func classify(role: String, subrole: String, actions: [String] = [],
                         enabled: Bool = true, busy: Bool = false) -> Kind? {
        guard enabled else { return nil }
        switch subrole {
        case "AXCloseButton": return .close
        case "AXMinimizeButton": return .minimize
        case "AXZoomButton", "AXFullScreenButton": return .zoom
        default: break
        }
        if role.hasSuffix("Button") || subrole.hasSuffix("Button")
            || ["AXCheckBox", "AXSwitch", "AXDisclosureTriangle", "AXIncrementor", "AXLink",
                "AXMenuItem", "AXMenuBarItem", "AXTab", "AXToggle", "AXColorWell"].contains(role)
            || ["AXSwitch", "AXIncrementArrow", "AXDecrementArrow"].contains(subrole)
            || actions.contains(kAXPressAction) { return .button }
        return busy || role == "AXBusyIndicator" || role == "AXProgressIndicator" ? .busy : nil
    }

    static func trafficLight(at point: CGPoint, in frame: CGRect) -> Target? {
        guard frame.width >= 70, frame.height >= 22, frame.contains(point) else { return nil }
        let x = point.x - frame.minX, y = point.y - frame.minY
        var best: Target?
        var distance: CGFloat = 8.5
        for (left, top, spacing): (CGFloat, CGFloat, CGFloat) in [(16,16,23), (26,26,23), (17,25,20), (14,12,20)] {
            for (index, kind) in [Kind.close, .minimize, .zoom].enumerated() {
                let cx = left + spacing * CGFloat(index), d = hypot(x - cx, y - top)
                if d < distance {
                    distance = d
                    best = Target(kind: kind, frame: CGRect(x: frame.minX + cx - 9, y: frame.minY + top - 9,
                                                           width: 18, height: 18))
                }
            }
        }
        return best
    }

    private static func fallback(_ point: CGPoint) -> Target? {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                                   kCGNullWindowID) as? [[String: Any]] else { return nil }
        for window in list {
            guard window[kCGWindowLayer as String] as? Int == 0,
                  let bounds = window[kCGWindowBounds as String] as? [String: Any],
                  let frame = CGRect(dictionaryRepresentation: bounds as CFDictionary),
                  frame.contains(point) else { continue }
            return trafficLight(at: point, in: frame)
        }
        return nil
    }

    static func hit(_ point: CGPoint, trusted: Bool) -> Target? {
        guard trusted else { return fallback(point) }
        let system = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(system, 0.065)
        var element: AXUIElement?
        guard AXUIElementCopyElementAtPosition(system, Float(point.x), Float(point.y), &element) == .success,
              let element else { return fallback(point) }
        return resolve(element, at: point)
    }

    static func resolve(_ element: AXUIElement, at point: CGPoint) -> Target? {
        // Icons and text frequently receive hit tests for their enclosing button.
        let keys = [kAXRoleAttribute, kAXSubroleAttribute, kAXEnabledAttribute, kAXPositionAttribute,
                    kAXSizeAttribute, kAXParentAttribute, kAXElementBusyAttribute] as CFArray
        var node = element
        let deadline = ProcessInfo.processInfo.systemUptime + 0.10
        for _ in 0..<12 {
            guard ProcessInfo.processInfo.systemUptime < deadline else { break }
            var result: CFArray?
            guard AXUIElementCopyMultipleAttributeValues(node, keys, [], &result) == .success,
                  let values = result as? [AnyObject], values.count == 7 else { break }
            let role = values[0] as? String ?? "", sub = values[1] as? String ?? ""
            if sub == "AXSecureTextField" || (values[2] as? Bool) == false { return nil }
            let busy = values[6] as? Bool == true
            if role == "AXApplication" || role == "AXWindow" {
                return busy ? Target(kind: .busy, frame: .zero) : nil
            }
            var kind = classify(role: role, subrole: sub, busy: busy)
            if kind == nil {
                var names: CFArray?
                if AXUIElementCopyActionNames(node, &names) == .success {
                    kind = classify(role: role, subrole: sub, actions: names as? [String] ?? [])
                }
            }
            if let kind {
                var origin = CGPoint.zero, size = CGSize.zero
                var rect = CGRect(x: point.x - 5, y: point.y - 5, width: 10, height: 10)
                if CFGetTypeID(values[3]) == AXValueGetTypeID(), CFGetTypeID(values[4]) == AXValueGetTypeID(),
                   AXValueGetValue(values[3] as! AXValue, .cgPoint, &origin),
                   AXValueGetValue(values[4] as! AXValue, .cgSize, &size),
                   size.width > 0, size.height > 0 {
                    rect = CGRect(origin: origin, size: size)
                    guard rect.insetBy(dx: -1, dy: -1).contains(point) else { return nil }
                }
                return Target(kind: kind, frame: rect)
            }
            guard CFGetTypeID(values[5]) == AXUIElementGetTypeID() else { break }
            node = values[5] as! AXUIElement
        }
        return nil
    }
}
