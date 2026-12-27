import AppKit

@main @MainActor
struct Checks {
    static func main() throws {
        let art = try Artwork(resources: URL(fileURLWithPath: "Assets"))
        for cat in Cat.allCases {
            let counts = [6, 8, 8, 4, 5, 8, 6, 6, 6, 8, 8, 4] + Array(repeating: 8, count: 8)
            for (row, count) in counts.enumerated() {
                for column in 0..<count {
                    let frame = art.sprite(cat, Pose(row, column))
                    let canvas = CGContext(data: nil, width: 24, height: 26, bitsPerComponent: 8,
                                           bytesPerRow: 24, space: nil, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.alphaOnly.rawValue))!
                    canvas.draw(frame, in: CGRect(x: 0, y: 0, width: 24, height: 26))
                    let alpha = canvas.data!.assumingMemoryBound(to: UInt8.self)
                    precondition((0..<624).contains { alpha[$0] > 200 }, "Blank \(cat) frame \(row).\(column)")
                }
            }
        }
        precondition(art.meow.duration > 0.5 && art.meow.duration < 2)
        print("PASS \(Cat.allCases.count * 141) sprite cells and meow")

        for i in 0..<16 {
            let angle = Double(i) * .pi / 8
            precondition(Pose.look(CGPoint(x: sin(angle), y: cos(angle))) == Pose(9 + i / 8, i % 8))
        }
        var routine = Routine()
        let right = CGPoint(x: 1, y: 0)
        func pose(_ t: Double) -> Pose { routine.pose(for: .pixel, at: t, offset: right) }
        let idle = [0.0, 2, 4, 8, 12, 15.5, 16.5].map { pose($0).row }
        precondition(idle == [9, 0, 6, 7, 8, 5, 15])
        precondition(pose(17).accent == .sleep)
        routine.moved(at: 20)
        precondition(routine.action == .wake && pose(20).row == 15 && pose(21.1) == Pose(9, 4))
        routine.respond(.paw, at: 21)
        precondition(pose(21.1).mirrored && !routine.pose(for: .real, at: 21.1, offset: right).mirrored)
        routine.respond(.jump, at: 22)
        precondition(pose(22.28).lift > 0.3 && pose(22.65).lift == 0)
        precondition(routine.pose(for: .real, at: 22.28, offset: right, reduced: true).lift == 0)
        routine.respond(.nap, at: 23)
        precondition(pose(24.2).accent == .sleep)
        routine.respond(.up, at: 25)
        precondition(pose(25.1).row == 14 && pose(25.1).mirrored)
        routine.respond(.down, at: 26)
        precondition(pose(26.1).row == 14 && !pose(26.1).mirrored)
        print("PASS 16 directions, interactions, idle, sleep, wake and reduced motion")

        for count in 1...2 {
            for h: CGFloat in [36, 64, 96] {
                for screen in [CGRect(x: 0, y: 62, width: 1470, height: 861),
                               CGRect(x: -1920, y: -300, width: 1920, height: 1080)] {
                    var chase = Chase()
                    let width = Chase.span(height: h, count: count)
                    for x in [screen.midX, screen.maxX, screen.minX, screen.minX + 20, screen.maxX - 30] {
                        for y in [screen.midY, screen.maxY + 24, screen.minY - 58, screen.minY, screen.maxY] {
                            let pointer = CGPoint(x: x, y: y)
                            for _ in 0..<90 {
                                chase.follow(pointer, in: screen, height: h, count: count, dt: 1.0 / 60)
                                let p = chase.center!
                                precondition(screen.contains(CGRect(x: p.x - width / 2, y: p.y - h / 2,
                                                                    width: width, height: h * 1.48)))
                            }
                            let p = chase.center!
                            precondition(chase.run == nil, "Never settled at \(pointer)")
                            precondition(hypot(p.x - x, p.y - y) < width * 1.7 + 58)
                            for i in 0..<count {
                                let actorX = p.x + (CGFloat(i) - CGFloat(count - 1) / 2) * h * 1.04
                                precondition(hypot(actorX - x, p.y - y) >= h * 0.54)
                            }
                        }
                    }
                }
            }
        }
        print("PASS 300 chase paths including corners, Dock and negative display coordinates")

        let area = CGRect(x: 0, y: 0, width: 1800, height: 800)
        for speed in [220.0, 450.0, 820.0] {
            var chase = Chase()
            chase.move(to: CGPoint(x: 461, y: 400), height: 64, dt: 0, reduced: true)
            for frame in 0...60 {
                let point = CGPoint(x: 400 + speed * Double(frame) / 60, y: 400)
                chase.follow(point, in: area, height: 64, count: 1, dt: 1.0 / 60)
            }
            precondition(chase.center!.x < 400 + speed - 50 && chase.run?.row == (speed < 300 ? 18 : 1))
        }
        print("PASS pointer crossings at 220, 450 and 820 pt/s")
        var distances = [CGFloat]()
        for fps in [30, 60, 120] {
            var chase = Chase()
            chase.move(to: .zero, height: 64, dt: 0, reduced: false)
            for _ in 0..<(fps/10) {
                chase.move(to: CGPoint(x: 100, y: 0), height: 64, dt: 1 / Double(fps), reduced: false)
            }
            distances.append(chase.center!.x)
        }
        precondition(distances.max()! - distances.min()! < 0.001)
        print("PASS same spring position after 100 ms at 30, 60 and 120 Hz")
        checkButtons(art)
        checkActions()
        checkShake()
    }

    static func checkActions() {
        var routine = Routine()
        let right = CGPoint(x: 85, y: 0)
        var ink = [ElsaMark](repeating: ElsaMark(), count: Int(ElsaInkLimit))
        let actions: [Reaction] = [.left, .right, .bothPaws, .yarn, .release, .volume, .gentle, .dizzy, .load,
                                   .up, .down, .move, .nap, .wake, .stretch, .jump, .paw, .curious, .groom]
        for a in actions {
            routine.respond(a, at: 1)
            for frame in 0...321 {
                let t = 1 + Double(frame) / 120
                let p = routine.pose(for: .pixel, at: t, offset: right)
                precondition((0..<20).contains(p.row) && (0..<8).contains(p.column))
                precondition(p.sway.isFinite && p.lift.isFinite && p.phase.isFinite)
                let n = elsaEffects(p, true, ElsaPoint(x: 2, y: -1), &ink)
                precondition(n <= ElsaInkLimit && (n == 0) == (p.accent == .none))
                precondition(ink.prefix(Int(n)).allSatisfy { $0.x.isFinite && $0.y.isFinite && $0.size >= 0 })
                let calm = routine.pose(for: .pixel, at: t, offset: right, reduced: true)
                precondition(calm.sway == 0 && calm.lift == 0)
            }
        }
        for (action, index, effect): (Reaction, Int, ElsaAccent) in [
            (.left, 39, .none), (.right, 39, .none), (.bothPaws, 3, .none),
            (.yarn, 6, .yarn), (.gentle, 13, .heart), (.volume, 10, .voice), (.move, 50, .none)] {
            routine.respond(action, at: 0)
            let p = routine.pose(for: .pixel, at: 0.22, offset: right)
            precondition(p.row == elsaExtra(Int32(index)).row && p.column == index % 8 && p.accent == effect)
            if action == .left || action == .right { precondition(p.mirrored == (action == .right)) }
        }
        routine.respond(.dizzy, at: 1)
        precondition(routine.pose(for: .pixel, at: 2.5, offset: right).accent == .stars)
        routine.respond(.load, at: 1)
        precondition(routine.pose(for: .pixel, at: 2.5, offset: right).accent == .load)
        for action in [Reaction.up, .down, .volume] {
            for frame in 0...175 { elsaPulse(&routine, action, Double(frame)/100, 1) }
            precondition(routine.since == 0 && routine.until > 1.75)
            if action == .volume {
                precondition(routine.pose(for: .pixel, at: 1.76, offset: right).column == 3)
                elsaPulse(&routine, action, 1.80, 0)
                precondition(routine.pose(for: .pixel, at: 1.82, offset: right).column == 0)
            } else {
                precondition(abs(routine.until/0.6 - (routine.until/0.6).rounded()) < 0.0001)
            }
        }
        var chase = Chase()
        let p = ElsaPoint(x: 80, y: 50)
        chase.previous = p
        chase.stillFor = 0.04
        precondition(elsaProbeTarget(&chase, p) && !elsaProbeTarget(&chase, p))
        precondition(!elsaProbeTarget(&chase, ElsaPoint(x: 79, y: 39)) && !chase.checked)
        chase.move(to: CGPoint(x: 0, y: 150), height: 64, dt: 0, reduced: false)
        chase.move(to: CGPoint(x: 2, y: 250), height: 64, dt: 0.01, reduced: false)
        precondition(chase.gait.row == 19 && chase.gait.column >= 4)
        chase.move(to: CGPoint(x: 2, y: 0), height: 64, dt: 0.01, reduced: false)
        precondition(chase.gait.row == 19 && chase.gait.column < 4)
        print("PASS 19 action timelines at 120 Hz, both scroll directions, volume streams, vertical travel and effects")
    }

    static func checkShake() {
        for (distance, expected): (Double, Reaction) in [(3, .none), (16, .gentle), (95, .dizzy)] {
            var shake = ElsaShake()
            for i in 0...10 {
                let p = ElsaPoint(x: i % 2 == 0 ? distance : 0, y: 5)
                precondition(elsaShakeStep(&shake, p, Double(i)*0.08, false) == (i == 5 ? expected : .none))
            }
        }
        var shake = ElsaShake()
        for i in 0...50 {
            let p = ElsaPoint(x: Double(i) * 35, y: 0)
            precondition(elsaShakeStep(&shake, p, Double(i)*0.04, false) == .none)
        }
        for i in 0...50 {
            let p = ElsaPoint(x: i % 2 == 0 ? 125 : 0, y: 0)
            precondition(elsaShakeStep(&shake, p, 5+Double(i)*0.04, true) == .none)
        }
        print("PASS gentle and hard shakes, cooldown, jitter, long straight sweeps and drag suppression")
    }

    static func checkButtons(_ art: Artwork) {
        for cat in Cat.allCases {
            for aim in [ElsaAim.high, .side, .low] {
                let pose = aim == .high ? Pose(Int(ElsaReachRow), 3) : elsaExtra(aim == .side ? 39 : 47)
                let cell = NSBitmapImageRep(cgImage: art.sprite(cat, pose))
                let pad = elsaContact(cat == .pixel, false, aim)
                let x = Double(cell.pixelsWide) / 2 + pad.x * Double(cell.pixelsHigh)
                let y = (0.5 - pad.y) * Double(cell.pixelsHigh)
                let color = cell.colorAt(x: Int(x.rounded()), y: Int(y.rounded()))!.usingColorSpace(.sRGB)!
                precondition(color.alphaComponent > 0.95, "Missing pad at \(x), \(y)")
                if aim == .high { precondition(color.alphaComponent > 0.95 && color.redComponent - color.greenComponent > 0.12) }
            }
        }
        let screen = CGRect(x: -1470, y: -235, width: 1470, height: 890)
        var checks = 0
        for mode in Mode.allCases {
            let n = mode.cats.count
            for h in [36.0, 64, 96] {
                for right in [true, false] {
                    for (y, aim): (Double, ElsaAim) in [(screen.maxY-16, .high), (screen.midY, .side), (screen.minY+14, .low)] {
                        let p = ElsaPoint(x: right ? screen.maxX - 20 : screen.minX + 16, y: y)
                        var chase = Chase()
                        let last = aim == .high ? 3 : 7
                        elsaReach(&chase, p, screen.limits, h, n, mode == .real, 0, false, false)
                        precondition(elsaTouchStep(&chase, p, 0.2, h, false) && chase.tap.aim == aim)
                        precondition(chase.tap.frame > 0 && chase.tap.frame < last)
                        var hover = chase
                        precondition(elsaTouchStep(&hover, p, 2.38, h, false) && hover.tap.frame == 0)
                        precondition(!elsaTouchStep(&hover, p, 2.41, h, false))
                        elsaReach(&chase, p, screen.limits, h, n, mode == .real, 1, true, false)
                        precondition(elsaTouchStep(&chase, p, 1.01, h, false) && chase.tap.frame < last)
                        precondition(elsaTouchStep(&chase, p, 1.06, h, false) && chase.tap.impact)
                        for (i, cat) in mode.cats.enumerated() {
                            let pose = elsaActorPose(&chase, Routine(), cat == .pixel, 1.06, p, i, false)
                            if i != (right ? n - 1 : 0) { precondition(pose == elsaLook(p)); continue }
                            precondition(elsaAimFor(pose) == aim && pose.column == last && pose.mirrored == right)
                            let pad = elsaContact(cat == .pixel, pose.mirrored, aim)
                            let x = elsaActorX(chase.position.x, h, i, n) + h * pad.x
                            precondition(abs(x - p.x) < 0.01 && abs(chase.position.y + h * pad.y - p.y) < 0.01)
                        }
                        precondition(elsaTouchStep(&chase, p, 2, h, false) && chase.tap.frame == last && !chase.tap.impact)
                        elsaRelease(&chase, 2)
                        var prior = last
                        for i in 0..<22 {
                            precondition(elsaTouchStep(&chase, p, 2 + Double(i)/100, h, false) && chase.tap.frame <= prior)
                            prior = chase.tap.frame
                        }
                        precondition(prior == 0 && !elsaTouchStep(&chase, p, 2.25, h, false))
                        elsaReach(&chase, p, screen.limits, h, n, mode == .real, 3, true, false)
                        elsaRelease(&chase, 3.01)
                        precondition(elsaTouchStep(&chase, p, 3.1, h, false) && chase.tap.frame == last)
                        elsaReach(&chase, p, screen.limits, h, n, mode == .real, 4, true, true)
                        precondition(elsaTouchStep(&chase, p, 4, h, true) && chase.tap.frame == last && !chase.tap.impact)
                        precondition(!elsaTouchStep(&chase, ElsaPoint(x: p.x, y: p.y - 30), 4.1, h, true))
                        checks += 1
                    }
                }
            }
        }
        print("PASS pink pad pixels, \(checks) high, side and low targets, hold, short tap, retreat and reduced motion")
    }
}
