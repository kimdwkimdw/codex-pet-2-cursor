// Drive the same chase, poses and AppKit drawing as the desktop with a repeatable pointer path.
import AppKit

@main @MainActor
struct Preview {
    static func main() throws {
        _ = NSApplication.shared
        let art = try Artwork(resources: URL(fileURLWithPath: "Assets"))
        let view = CatView(art: art)
        let canvas = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1280, pixelsHigh: 640,
                                      bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                      colorSpaceName: .deviceRGB, bytesPerRow: 5120, bitsPerPixel: 32)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: canvas)!
        let context = NSGraphicsContext.current!.cgContext
        if CommandLine.arguments.contains("--actions") {
            Self.actions(view, canvas, context)
            return
        }
        if CommandLine.arguments.contains("--close") {
            closeButtons(view, canvas, context)
            return
        }
        let backdrop = CGRect(x: 0, y: 134, width: 1280, height: 506)
        let area = CGRect(x: 0, y: 190, width: 1280, height: 450)
        let h: CGFloat = 164
        let y = area.minY + h / 2 + 3
        var chase = Chase()
        var routine = Routine()
        var mode = Mode.pixel
        var description = "마우스를 따라 달려요"
        var click = -1.0
        var lastX = 610.0
        let arrow = NSCursor.arrow
        let font = NSFont.systemFont(ofSize: 40, weight: .bold)
        let title = font.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: 40) } ?? font
        chase.move(to: CGPoint(x: lastX - 156, y: y), height: h, dt: 0, reduced: true)
        let actions: [Int: (Reaction, String)] = [
            0: (.paw, "마우스를 따라 달려요"),
            81: (.left, "클릭하면 앞발로 톡"),
            111: (.jump, "더블 클릭하면 점프"),
            144: (.paw, "반대쪽으로도 달려요"),
            211: (.right, "우클릭하면 오른발로 톡"),
            264: (.up, "스크롤을 따라 데굴데굴"),
            284: (.down, "스크롤을 따라 데굴데굴"),
            306: (.paw, "둘이 함께 따라와요"),
            380: (.jump, "함께 뛰어올라요"),
            415: (.groom, "잠깐 그루밍할 시간"),
            483: (.nap, "가만히 있으면 새근새근"),
        ]
        for step in 0..<1140 {
            autoreleasepool {
                let frame = step / 2
                let t = Double(step) / 60
                func sweep(_ start: Int, _ end: Int) -> Double {
                    let u = min(1, max(0, (Double(step) / 2 - Double(start)) / Double(end - start)))
                    return u * u * (3 - 2 * u)
                }
                let x = 610 + 445 * sweep(24, 64) - 821 * sweep(161, 193) + 672 * sweep(326, 360)
                let pointer = CGPoint(x: x, y: y)
                if frame == 144 { mode = .real }
                if frame == 306 { mode = .both }
                if x != lastX { routine.moved(at: t) }
                lastX = x
                if step.isMultiple(of: 2), let (reaction, caption) = actions[frame] {
                    description = caption
                    routine.respond(reaction, at: t)
                    if [.left, .right, .jump].contains(reaction) { click = t }
                }
                chase.follow(pointer, in: area, height: h, count: mode.cats.count, dt: 1.0 / 60)
                view.display(mode.cats, height: h, chase: chase, routine: routine, at: t, pointer: pointer)
                NSColor(srgbRed: 0.084, green: 0.088, blue: 0.21, alpha: 1).setFill()
                NSRect(x: 0, y: 0, width: 1280, height: 640).fill()
                context.draw(art.rooftop, in: backdrop)
                view.drawCats(in: context)
                if t - click < 0.4 {
                    let r = 14 + 89 * (t - click)
                    context.setStrokeColor(NSColor.white.withAlphaComponent(0.9 - (t - click) * 2.25).cgColor)
                    context.setLineWidth(3)
                    context.strokeEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
                }
                let size = arrow.image.size
                arrow.image.draw(in: NSRect(x: x - arrow.hotSpot.x * 2, y: y - (size.height - arrow.hotSpot.y) * 2,
                                             width: size.width * 2, height: size.height * 2))
                "Elsa Cursor".draw(at: CGPoint(x: 54, y: 48), withAttributes: [.font: title, .foregroundColor: NSColor.white])
                let lilac = NSColor(srgbRed: 0.75, green: 0.75, blue: 1, alpha: 1)
                mode.title.draw(at: CGPoint(x: 303, y: 54), withAttributes: [
                    .font: NSFont.systemFont(ofSize: 28, weight: .bold), .foregroundColor: lilac])
                let label = NSAttributedString(string: description, attributes: [
                    .font: NSFont.systemFont(ofSize: 32, weight: .semibold), .foregroundColor: NSColor.white])
                label.draw(at: CGPoint(x: 1226 - label.size().width, y: 52))
                lilac.setFill()
                NSRect(x: 0, y: 0, width: 1280 * Double(frame + 1) / 570, height: 5).fill()
                FileHandle.standardOutput.write(Data(bytes: canvas.bitmapData!, count: canvas.bytesPerRow * 640))
            }
        }
    }

    // Two simulated title bars. Input and painting use the desktop's native timing and assets.
    static func closeButtons(_ view: CatView, _ canvas: NSBitmapImageRep, _ g: CGContext) {
        let area = CGRect(x: 0, y: 0, width: 640, height: 640)
        let h = 226.0
        var chases = [Chase(), Chase()]
        let arrow = NSCursor.arrow
        for frame in 0..<216 {
            autoreleasepool {
                let t = Double(frame) / 60
                for i in 0...1 {
                    let mac = i == 0
                    let sign = mac ? 1.0 : -1.0
                    let target = CGPoint(x: mac ? 109 : 523, y: 458)
                    let approach = 1 - elsaEase((t - 0.15) / 0.6)
                    let mouse = CGPoint(x: target.x + sign * 190 * approach, y: target.y - 160 * approach)
                    let down = frame == 89, up = frame == 124
                    var chase = chases[i]
                    if frame == 0 {
                        chase.move(to: CGPoint(x: target.x + sign * 395, y: 266),
                                   height: h, dt: 0, reduced: true)
                    }
                    if frame == 49 || down {
                        elsaReach(&chase, mouse.point, area.limits, h, 1, !mac, t, down, false)
                    }
                    if up { elsaRelease(&chase, t) }
                    if !elsaTouchStep(&chase, mouse.point, t, h, false) {
                        chase.follow(mouse, in: area, height: h, count: 1, dt: 1.0 / 60)
                    }
                    chases[i] = chase
                    g.saveGState()
                    g.translateBy(x: CGFloat(i * 640), y: 0)
                    g.clip(to: area)
                    NSColor(srgbRed: 0.095, green: 0.094, blue: 0.20, alpha: 1).setFill()
                    area.fill()
                    if frame < 124 {
                        drawWindow(mac, hover: frame >= 40, pressed: frame >= 89, at: target, view: view, in: g)
                    }
                    view.display([mac ? .pixel : .real], height: h, chase: chase, routine: Routine(),
                                 at: t, pointer: mouse)
                    view.drawCats(in: g)
                    let size = arrow.image.size, zoom = 2.25
                    arrow.image.draw(in: CGRect(x: mouse.x - arrow.hotSpot.x * zoom,
                        y: mouse.y - (size.height - arrow.hotSpot.y) * zoom,
                        width: size.width * zoom, height: size.height * zoom))
                    let title = NSAttributedString(string: mac ? "macOS" : "Windows", attributes: [
                        .font: NSFont.systemFont(ofSize: 31, weight: .semibold), .foregroundColor: NSColor.white])
                    title.draw(at: CGPoint(x: 320 - title.size().width / 2, y: 51))
                    g.restoreGState()
                }
                FileHandle.standardOutput.write(Data(bytes: canvas.bitmapData!, count: canvas.bytesPerRow * 640))
            }
        }
    }

    static func drawWindow(_ mac: Bool, hover: Bool, pressed: Bool, at p: CGPoint, view: CatView, in g: CGContext) {
        g.saveGState()
        let window = CGRect(x: 50, y: 130, width: 540, height: 377)
        NSBezierPath(roundedRect: window, xRadius: mac ? 32 : 19, yRadius: mac ? 32 : 19).addClip()
        NSColor(srgbRed: 0.94, green: 0.945, blue: 0.98, alpha: 1).setFill()
        window.fill()
        g.draw(view.art.rooftop, in: CGRect(x: -40, y: 130, width: 725, height: 279))
        g.translateBy(x: p.x, y: p.y)
        if mac {
            for (j, color) in [NSColor.systemRed, .systemYellow, .systemGreen].enumerated() {
                color.setFill()
                g.fillEllipse(in: CGRect(x: j*70 - 22, y: -22, width: 44, height: 44))
            }
        } else if hover {
            NSColor(srgbRed: pressed ? 0.8 : 0.92, green: 0.06, blue: 0.14, alpha: 1).setFill()
            g.fill(CGRect(x: -67, y: -49, width: 134, height: 98))
        }
        let dark = NSColor(srgbRed: 0.14, green: 0.14, blue: 0.24, alpha: 1)
        g.setStrokeColor(dark.cgColor)
        g.setLineWidth(3.5)
        if !mac {
            g.stroke(CGRect(x: -142, y: -15, width: 30, height: 30))
            g.strokeLineSegments(between: [CGPoint(x: -270, y: 0), CGPoint(x: -238, y: 0)])
            if hover { g.setStrokeColor(NSColor.white.cgColor) }
        }
        if !mac || hover {
            let d: CGFloat = mac ? 10 : 17
            g.strokeLineSegments(between: [CGPoint(x: -d, y: -d), CGPoint(x: d, y: d),
                                           CGPoint(x: d, y: -d), CGPoint(x: -d, y: d)])
        }
        g.restoreGState()
    }
}
