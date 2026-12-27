import AppKit
import ImageIO

@MainActor
final class Artwork {
    private let sheets: [Cat: CGImage]
    private let reaches: [Cat: CGImage]
    private let actions: [Cat: CGImage]
    private var sprites = [Int: CGImage]()
    let rooftop: CGImage
    let meow: NSSound

    init(resources: URL) throws {
        func image(_ file: String) throws -> CGImage {
            let url = resources.appendingPathComponent(file)
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let result = CGImageSourceCreateImageAtIndex(source, 0, nil),
                  result.width <= 4096, result.height <= 4096 else {
                throw CocoaError(.fileReadCorruptFile, userInfo: [NSURLErrorKey: url])
            }
            // Decode once. Otherwise the first crop may inflate a whole sheet on the first click.
            guard let pixels = CGContext(data: nil, width: result.width, height: result.height,
                                         bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                         bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
                throw CocoaError(.fileReadUnknown)
            }
            pixels.draw(result, in: CGRect(x: 0, y: 0, width: result.width, height: result.height))
            guard let decoded = pixels.makeImage() else { throw CocoaError(.fileReadUnknown) }
            return decoded
        }
        var images = [Cat: CGImage]()
        for cat in Cat.allCases {
            let sheet = try image(cat.rawValue + ".webp")
            guard sheet.width == 1536 && sheet.height == 2288 else { throw CocoaError(.fileReadCorruptFile) }
            images[cat] = sheet
        }
        sheets = images
        reaches = [.pixel: try image("ReachPixel.png"), .real: try image("ReachReal.png")]
        guard reaches.values.allSatisfy({ $0.width == 1254 && $0.height == 1254 }) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        actions = [.pixel: try image("ActionsPixel.png"), .real: try image("ActionsReal.png")]
        guard actions.values.allSatisfy({ $0.width == 1536 && $0.height == 1664 }) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        rooftop = try image("Rooftop.png")
        guard let sound = NSSound(contentsOf: resources.appendingPathComponent("Meow.wav"),
                                  byReference: false) else { throw CocoaError(.fileReadCorruptFile) }
        meow = sound
    }

    func sprite(_ cat: Cat, _ pose: Pose) -> CGImage {
        let key = (cat == .pixel ? 0 : 256) + 8 * pose.row + pose.column
        if let hit = sprites[key] { return hit }
        let cell = elsaCrop(pose, cat == .pixel)
        let sheet = pose.row >= ElsaExtraRow ? actions[cat]! :
            pose.row == ElsaReachRow ? reaches[cat]! : sheets[cat]!
        let sprite = sheet.cropping(to: CGRect(x: Int(cell.x), y: Int(cell.y),
                                         width: Int(cell.width), height: Int(cell.height)))!
        sprites[key] = sprite
        return sprite
    }
}

@MainActor
final class CatView: NSView {
    let art: Artwork
    let preview: Bool
    var hover: ((CGPoint?) -> Void)?
    var click: ((Reaction) -> Void)?
    var drag: ((CGPoint?) -> Void)?
    private var marks = [ElsaMark](repeating: ElsaMark(), count: Int(ElsaInkLimit))
    private(set) var actors = [Actor]()

    struct Actor: Equatable {
        let cat: Cat
        let pose: Pose
        let rect: CGRect
        let opacity: CGFloat
        let cursor: CGPoint
    }

    init(art: Artwork, preview: Bool = false) {
        self.art = art
        self.preview = preview
        super.init(frame: .zero)
        if preview {
            addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited,
                .activeAlways, .inVisibleRect], owner: self))
        }
    }

    required init?(coder: NSCoder) { nil }

    override func mouseEntered(with event: NSEvent) { mouseMoved(with: event) }
    override func mouseMoved(with event: NSEvent) { hover?(convert(event.locationInWindow, from: nil)) }
    override func mouseDragged(with event: NSEvent) { drag?(convert(event.locationInWindow, from: nil)) }
    override func mouseUp(with event: NSEvent) { drag?(nil) }
    override func mouseExited(with event: NSEvent) { hover?(nil) }
    override func mouseDown(with event: NSEvent) { click?(event.clickCount == 2 ? .jump : .left) }
    override func rightMouseDown(with event: NSEvent) { click?(.right) }
    override func otherMouseDown(with event: NSEvent) { if event.buttonNumber == 2 { click?(.bothPaws) } }
    override func scrollWheel(with event: NSEvent) { click?(event.scrollingDeltaY > 0 ? .up : .down) }

    func display(_ cats: [Cat], height h: CGFloat, chase: Chase, routine: Routine, at now: TimeInterval,
                 pointer: CGPoint, origin: CGPoint = .zero, reduced: Bool = false) {
        guard let center = chase.center else { return }
        var snapshot = chase
        let newActors = cats.enumerated().map { i, cat in
            let x = elsaActorX(center.x, h, i, cats.count)
            let offset = CGPoint(x: pointer.x - x, y: pointer.y - center.y)
            var pose = elsaActorPose(&snapshot, routine, cat == .pixel, now, offset.point, i, reduced)
            if pose.accent == .yarn && cats.count == 2 && i != (pointer.x > center.x ? 1 : 0) {
                pose = snapshot.gait.row != 0 ? snapshot.gait : .look(offset)
            }
            let w = h * 192 / 208
            let rect = CGRect(x: x + h * pose.sway - origin.x - w / 2, y: center.y - origin.y - h / 2, width: w, height: h)
            let opacity = preview || chase.tap.active ? 1 : elsaOpacity(offset.x, offset.y, h)
            let relative = pose.accent == .yarn ? CGPoint(x: offset.x/h, y: offset.y/h - pose.lift) : .zero
            return Actor(cat: cat, pose: pose, rect: rect, opacity: opacity, cursor: relative)
        }
        guard newActors != actors else { return }
        actors = newActors
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.clear(dirtyRect)
        if preview { context.draw(art.rooftop, in: bounds) }
        drawCats(in: context)
    }

    func drawCats(in context: CGContext) {
        for actor in actors {
            let pose = actor.pose
            let rect = actor.rect
            let h = rect.height
            let ground = rect.minY - h * pose.baseline(actor.cat)
            let y = ground + pose.lift * h
            context.saveGState()
            context.setAlpha(actor.opacity)
            context.setFillColor(NSColor.black.withAlphaComponent(0.2).cgColor)
            let radius = h * (0.31 - pose.lift * 0.36)
            context.fillEllipse(in: CGRect(x: rect.midX - radius, y: rect.minY, width: radius * 2, height: h * 0.064))
            if pose.accent == .sleep {
                context.setFillColor(NSColor(srgbRed: 0.95, green: 0.67, blue: 0.26, alpha: 0.95).cgColor)
                context.fillEllipse(in: CGRect(x: rect.midX - h * 0.48, y: rect.minY - h * 0.025,
                                               width: h * 0.96, height: h * 0.145))
            }
            context.setShadow(offset: CGSize(width: 0, height: -1), blur: 2,
                              color: NSColor.black.withAlphaComponent(0.44).cgColor)
            context.saveGState()
            context.translateBy(x: rect.midX, y: y)
            if pose.mirrored { context.scaleBy(x: -1, y: 1) }
            context.interpolationQuality = actor.cat == .pixel && h >= 96 ? .none : .high
            context.draw(art.sprite(actor.cat, pose),
                         in: CGRect(x: -rect.width / 2, y: 0, width: rect.width, height: h))
            context.restoreGState()
            if pose.accent != .none {
                context.setShadow(offset: CGSize(width: 0, height: -1), blur: 1.2,
                                  color: NSColor.black.withAlphaComponent(0.38).cgColor)
                context.translateBy(x: rect.midX, y: y + h / 2)
                let count = elsaEffects(pose, actor.cat == .pixel, actor.cursor.point, &marks)
                context.setLineCap(.round)
                for mark in marks.prefix(Int(count)) { draw(mark, in: context, height: h) }
            }
            context.restoreGState()
        }
    }

    private func draw(_ m: ElsaMark, in context: CGContext, height h: CGFloat) {
        let x = m.x*h, y = m.y*h, s = m.size*h
        let ink = NSColor(srgbRed: CGFloat(m.color >> 16)/255, green: CGFloat(m.color >> 8 & 255)/255,
                          blue: CGFloat(m.color & 255)/255, alpha: 1)
        switch m.shape {
        case .disk:
            context.setFillColor(ink.cgColor)
            context.fillEllipse(in: CGRect(x: x-s, y: y-s, width: 2*s, height: 2*s))
        case .stroke:
            context.setStrokeColor(ink.cgColor)
            context.setLineWidth(max(1, s))
            context.move(to: CGPoint(x: x, y: y))
            context.addLine(to: CGPoint(x: m.u*h, y: m.v*h))
            context.strokePath()
        case .heart:
            let heart = NSBezierPath()
            heart.move(to: NSPoint(x: x, y: y - s))
            heart.curve(to: NSPoint(x: x, y: y + s*0.46), controlPoint1: NSPoint(x: x-2*s, y: y+s*0.46),
                        controlPoint2: NSPoint(x: x-s*0.62, y: y+s*1.52))
            heart.curve(to: NSPoint(x: x, y: y - s), controlPoint1: NSPoint(x: x+s*0.62, y: y+s*1.52),
                        controlPoint2: NSPoint(x: x+2*s, y: y+s*0.46))
            ink.setFill()
            heart.fill()
        case .voice:
            let box = CGRect(x: x-h*0.40, y: y-h*0.12, width: h*0.80, height: h*0.29)
            ink.setFill()
            NSBezierPath(roundedRect: box, xRadius: h*0.10, yRadius: h*0.10).fill()
            let text = NSAttributedString(string: m.size > 0 ? "MEOW!" : "…", attributes: [
                .font: NSFont.systemFont(ofSize: h*0.16, weight: .heavy),
                .foregroundColor: NSColor(srgbRed: 0.17, green: 0.12, blue: 0.31, alpha: 1)])
            context.setShadow(offset: .zero, blur: 0, color: nil)
            text.draw(at: CGPoint(x: x - text.size().width/2, y: y + h*0.065 - text.size().height/2))
        }
    }
}
