import AppKit

extension Preview {
    // Script only the inputs. Every cat, contact point and effect goes through the app renderer.
    static func actions(_ view: CatView, _ canvas: NSBitmapImageRep, _ g: CGContext) {
        let chapters: [(String, String, Reaction, Int)] = [
            ("Move", "속도에 맞춰 걷고 달려요", .move, 120),
            ("Left click", "왼발로 톡", .left, 72),
            ("Right click", "오른발로 톡", .right, 72),
            ("Middle click", "양발을 번쩍", .bothPaws, 63),
            ("Drag yarn", "드래그하면 실뭉치를 잡아요", .yarn, 144),
            ("Load", "로딩을 기다려요", .load, 90),
            ("Scroll", "스크롤 방향으로 굴러요", .up, 108),
            ("Volume", "음량에 맞춰 야옹", .volume, 120),
            ("Shake gently", "살살 흔들면 골골", .gentle, 123),
            ("Shake hard", "세게 흔들면 어질어질", .dizzy, 150),
            ("Rest", "가만히 두면 새근새근", .nap, 144),
            ("Wake", "일어나서 기지개를 켜요", .stretch, 108),
            ("Close", "닫기", .none, 84), ("Minimize", "최소화", .none, 84),
            ("Zoom", "확대 · 전체 화면", .none, 84), ("Button", "옆으로 뻗어 누르기", .none, 84),
            ("Check box", "아래로 뻗어 누르기", .none, 84)
        ]
        let total = chapters.reduce(0) { $0 + $1.3 }
        let stage = CGRect(x: 0, y: 134, width: 1280, height: 506)
        let h = 216.0, ground = 212.0, midY = ground + h / 2
        let cats = Cat.allCases
        let width = 1280.0 / Double(cats.count)
        let arrow = NSCursor.arrow
        let lilac = NSColor(srgbRed: 0.75, green: 0.76, blue: 1, alpha: 1)
        var elapsed = 0
        for (chapter, (name, caption, action, length)) in chapters.enumerated() {
            var tracks = Array(repeating: Chase(), count: cats.count)
            for f in 0..<length {
                autoreleasepool {
                    let t = Double(f) / 60
                    NSColor(srgbRed: 0.084, green: 0.088, blue: 0.21, alpha: 1).setFill()
                    NSRect(x: 0, y: 0, width: 1280, height: 640).fill()
                    g.draw(view.art.rooftop, in: stage)
                    for (i, cat) in cats.enumerated() {
                        var chase = tracks[i]
                        let center = CGPoint(x: (Double(i) + 0.5) * width, y: midY)
                        var pointer = CGPoint(x: center.x + (i == 0 ? 250 : -250), y: midY + 15)
                        var routine = Routine()
                        routine.respond(action, at: 0)
                        if f == 0 { chase.move(to: center, height: h, dt: 0, reduced: true) }
                        switch action {
                        case .move:
                            let shift = 180 * sin(t * .pi)
                            let target = CGPoint(x: center.x + shift, y: midY)
                            chase.move(to: target, height: h, dt: 1 / 60, reduced: false)
                            pointer.x = target.x + (cos(t * .pi) >= 0 ? 108 : -108)
                            routine.respond(at: t)
                        case .left, .right: routine.respond(action, at: f < 36 ? 0 : 0.6)
                        case .yarn:
                            pointer = CGPoint(x: center.x + 210 * cos(3.9*t), y: midY + 84*sin(6.8*t) + 12)
                            if t >= 2.13 { routine.respond(.release, at: 2.13) }
                        case .up:
                            if f >= 54 { routine.respond(.down, at: 0.9) }
                        case .volume:
                            routine.until = 2
                            elsaPulse(&routine, .volume, t, t > 1.68 ? 0 : elsaEase(t/0.95))
                        case .none:
                            let button = chapter - 12
                            let x = center.x - (button < 3 ? 90 : 82)
                            let y = midY + (button < 3 ? 71 : button == 3 ? 0 : -88)
                            let approach = 1 - elsaEase(t / 0.23)
                            pointer = CGPoint(x: x - 52 * approach, y: y - 65 * approach)
                            if f == 15 || f == 34 {
                                let area = CGRect(x: 0, y: 0, width: 1280, height: 640)
                                elsaReach(&chase, pointer.point, area.limits, h, 1, cat == .real, t, f == 34, false)
                                let expected: ElsaAim = button < 3 ? .high : button == 3 ? .side : .low
                                precondition(chase.tap.aim == expected)
                            }
                            if f == 57 { elsaRelease(&chase, t) }
                            _ = elsaTouchStep(&chase, pointer.point, t, h, false)
                            drawTarget(at: CGPoint(x: x, y: y), button: button, down: (34..<57).contains(f),
                                       toggled: f >= 57, in: g)
                        default: break
                        }
                        tracks[i] = chase
                        view.display([cat], height: h, chase: chase, routine: routine, at: t, pointer: pointer)
                        view.drawCats(in: g)
                        if action == .none || action == .yarn || action == .move {
                            let size = arrow.image.size, scale = 1.7
                            arrow.image.draw(in: CGRect(x: pointer.x - arrow.hotSpot.x * scale,
                                y: pointer.y - (size.height - arrow.hotSpot.y) * scale,
                                width: size.width * scale, height: size.height * scale))
                        }
                    }
                    String(format: "%02d", chapter+1).draw(at: CGPoint(x: 58, y: 49), withAttributes: [
                        .font: NSFont.monospacedDigitSystemFont(ofSize: 29, weight: .medium), .foregroundColor: lilac])
                    name.draw(at: CGPoint(x: 126, y: 43), withAttributes: [
                        .font: NSFont.systemFont(ofSize: 40, weight: .bold), .foregroundColor: NSColor.white])
                    let title = NSAttributedString(string: caption, attributes: [
                        .font: NSFont.systemFont(ofSize: 32, weight: .semibold), .foregroundColor: NSColor.white])
                    title.draw(at: CGPoint(x: 1224 - title.size().width, y: 48))
                    lilac.setFill()
                    NSRect(x: 0, y: 0, width: 1280 * Double(elapsed+1)/Double(total), height: 5).fill()
                    elapsed += 1
                    FileHandle.standardOutput.write(Data(bytes: canvas.bitmapData!, count: canvas.bytesPerRow * 640))
                }
            }
        }
    }

    static func drawTarget(at point: CGPoint, button: Int, down: Bool, toggled: Bool, in g: CGContext) {
        g.saveGState()
        defer { g.restoreGState() }
        g.translateBy(x: point.x, y: point.y)
        let purple = NSColor(srgbRed: 0.36, green: 0.29, blue: 0.79, alpha: 1)
        g.setShadow(offset: CGSize(width: 0, height: -6), blur: 14, color: NSColor.black.withAlphaComponent(0.28).cgColor)
        if button < 3 {
            let start = CGFloat(-button*54)
            NSColor.white.setFill()
            NSBezierPath(roundedRect: CGRect(x: start-46, y: -36, width: 200, height: 72),
                         xRadius: 24, yRadius: 24).fill()
            g.setShadow(offset: .zero, blur: 0)
            for (j, color) in [NSColor.systemRed, .systemYellow, .systemGreen].enumerated() {
                (j == button && down ? color.shadow(withLevel: 0.28)! : color).setFill()
                g.fillEllipse(in: CGRect(x: start+CGFloat(54*j)-18, y: -18, width: 36, height: 36))
            }
            g.setStrokeColor(NSColor.black.withAlphaComponent(0.65).cgColor)
            g.setLineWidth(3)
            g.setLineCap(.round)
            if button == 0 { g.strokeLineSegments(between: [CGPoint(x:-7,y:-7), CGPoint(x:7,y:7), CGPoint(x:-7,y:7), CGPoint(x:7,y:-7)]) }
            if button == 1 { g.strokeLineSegments(between: [CGPoint(x:-8,y:0), CGPoint(x:8,y:0)]) }
            if button == 2 { g.stroke(CGRect(x:-7,y:-7,width:14,height:14)) }
        } else {
            (down || toggled ? purple : NSColor.white).setFill()
            let w = button == 3 ? 126.0 : 53.0
            NSBezierPath(roundedRect: CGRect(x: -w/2, y: -26, width: w, height: 52), xRadius: 13, yRadius: 13).fill()
            g.setShadow(offset: .zero, blur: 0)
            let title = NSAttributedString(string: button == 3 ? "확인" : toggled ? "✓" : "", attributes: [
                .font: NSFont.systemFont(ofSize: 26, weight: .bold), .foregroundColor: down || toggled ? NSColor.white : purple])
            title.draw(at: CGPoint(x: -title.size().width/2, y: -title.size().height/2))
        }
    }
}
