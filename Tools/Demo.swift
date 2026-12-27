// A 25.2 second storyboard. Run from a generated Elsa project after make preview.
import AppKit

@main @MainActor
struct Demo {
    static func main() throws {
        _ = NSApplication.shared
        let art = try Artwork(resources: URL(fileURLWithPath: "Assets"))
        let view = CatView(art: art, preview: true)
        let canvas = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1280, pixelsHigh: 720,
                                      bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                      colorSpaceName: .deviceRGB, bytesPerRow: 5120, bitsPerPixel: 32)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: canvas)!
        let g = NSGraphicsContext.current!.cgContext
        let sky = NSColor(srgbRed: 0.095, green: 0.094, blue: 0.20, alpha: 1)
        let honey = NSColor(srgbRed: 1, green: 0.838, blue: 0.55, alpha: 1)
        let dawn = NSGradient(starting: sky.withAlphaComponent(0), ending: sky)!
        let arrow = NSCursor.arrow
        let area = CGRect(x: 0, y: 73, width: 1280, height: 460)
        let h = 232.0, midY = area.minY + h / 2 + 3
        var chase = Chase()
        var routine = Routine()
        let windows = Process(), closeFrames = Pipe()
        windows.executableURL = URL(fileURLWithPath: ".build/Preview")
        windows.arguments = ["--close"]
        windows.standardOutput = closeFrames

        func rounded(_ size: Double, _ weight: NSFont.Weight) -> NSFont {
            let font = NSFont.systemFont(ofSize: size, weight: weight)
            return font.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: size) } ?? font
        }
        let heading = rounded(65, .bold), caption = rounded(32, .medium)
        func text(_ string: String, _ y: Double, _ font: NSFont, color: NSColor = .white) {
            let title = NSAttributedString(string: string, attributes: [.font: font, .foregroundColor: color])
            precondition(title.size().width < 1170)
            title.draw(at: CGPoint(x: round(640 - title.size().width / 2), y: y))
        }

        let scenes = [
            (360, "Codex Pet to Cursor", "Meet Elsa, in pixels and in fur."),
            (216, "You click. Elsa lends a paw.", "Clicks go straight to the app underneath."),
            (216, "From sprites to a walk cycle", "73 original poses + 68 new ones per look"),
            (180, "Drag to play", "A little yarn goes a long way."),
            (144, "Turn up the volume", "Watch the meter. Listen for a meow."),
            (180, "Even cats need a break", "Move the pointer to wake them up."),
            (216, "Try $codex-pet-2-cursor", "github.com/kimdwkimdw/codex-pet-2-cursor")
        ]
        for (chapter, (length, title, subtitle)) in scenes.enumerated() {
            if chapter == 1 { try windows.run() }
            chase = Chase()
            chase.move(to: CGPoint(x: 640, y: midY), height: h, dt: 0, reduced: true)
            routine.respond(at: 0)
            for frame in 0..<length {
                autoreleasepool {
                    let t = Double(frame) / 60
                    sky.setFill()
                    NSRect(x: 0, y: 0, width: 1280, height: 720).fill()
                    if chapter == 1 {
                        // Reuse the two title bars, hit targets and exact press timing from the app preview.
                        let data = closeFrames.fileHandleForReading.readData(ofLength: 640 * 5120)
                        precondition(data.count == 640 * 5120)
                        data.copyBytes(to: canvas.bitmapData! + 80 * 5120, count: data.count)
                    } else {
                        g.draw(art.rooftop, in: CGRect(x: 0, y: 0, width: 1280, height: 506))
                        dawn.draw(in: NSRect(x: 0, y: 415, width: 1280, height: 92), angle: 90)
                        for (i, x) in [78, 167, 1140, 1202, 1001, 203].enumerated() {
                            let r = 2.5 + 1.3 * sin(t * .pi + Double(i))
                            let y = [592, 665, 562, 640, 689, 518][i]
                            honey.withAlphaComponent(r * 0.23).setFill()
                            NSRect(x: Double(x)-r*2, y: Double(y)-1, width: r*4, height: 2).fill()
                            NSRect(x: Double(x)-1, y: Double(y)-r*2, width: 2, height: r*4).fill()
                        }
                        var p = CGPoint(x: 640 + h * 1.47, y: midY)
                        switch chapter {
                        case 0:
                            func sweep(_ a: Int, _ b: Int) -> Double {
                                elsaEase(Double(frame-a) / Double(b-a))
                            }
                            p.x += 201*sweep(38, 92) - 1090*sweep(150, 215) + 889*sweep(266, 328)
                            if frame < 38 { routine.respond(.gentle, at: -0.50) }
                            if frame == 38 { routine.respond(at: t) }
                            if frame == 101 { routine.respond(.jump, at: t) }
                            if frame == 224 { routine.respond(.up, at: t) }
                            if frame == 330 { routine.respond(.gentle, at: t) }
                            chase.follow(p, in: area, height: h, count: 2, dt: 1 / 60)
                        case 2:
                            let current = frame / 7 % 8
                            for j in 0..<8 {
                                let slot = CGRect(x: 174 + 117*j, y: 345, width: 110, height: 115)
                                (j == current ? honey : sky.withAlphaComponent(0.68)).setFill()
                                NSBezierPath(roundedRect: slot, xRadius: 12, yRadius: 12).fill()
                                g.draw(art.sprite(.pixel, elsaExtra(Int32(48+j))), in: slot.insetBy(dx: 9, dy: 8))
                            }
                            chase.position.x = 326 + t * 174
                            chase.gait = elsaExtra(Int32(48 + current))
                            chase.gait.lift = 0.02 * pow(sin(t * .pi * 2), 2)
                        case 3:
                            let arc = cos(2.9 * min(t, 2.6))
                            p.x = 640 + 436 * arc
                            p.y = 424 - 246 * arc * arc
                            if frame == 0 { routine.respond(.yarn, at: 0); routine.until = 2.6 }
                            if frame == 156 { routine.respond(.release, at: t) }
                        case 4:
                            if frame < 74 { elsaPulse(&routine, .volume, t, elsaEase(t / 0.7)) }
                        case 5:
                            if frame == 0 { routine.respond(.nap, at: -0.7) }
                            if frame == 85 { routine.respond(.stretch, at: t) }
                            p.x -= 76 * elsaEase((t - 1.36) / 0.5)
                        default:
                            if frame == 0 { routine.respond(.bothPaws, at: 0) }
                            if frame == 52 { routine.respond(.jump, at: t) }
                            if frame == 101 { routine.respond(.gentle, at: t) }
                        }
                        view.display(Cat.allCases, height: h, chase: chase, routine: routine, at: t, pointer: p)
                        view.drawCats(in: g)
                        if chapter == 0 || chapter == 3 || chapter == 5 {
                            let size = arrow.image.size
                            arrow.image.draw(in: CGRect(x: p.x - arrow.hotSpot.x * 2,
                                y: p.y - (size.height - arrow.hotSpot.y) * 2, width: size.width*2, height: size.height*2))
                        }
                    }
                    text(title, 580, heading)
                    text(subtitle, 533, caption, color: honey)
                    FileHandle.standardOutput.write(Data(bytes: canvas.bitmapData!, count: 720 * 5120))
                }
            }
            if chapter == 1 {
                windows.waitUntilExit()
                precondition(windows.terminationStatus == 0)
            }
        }
    }
}
