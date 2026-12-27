import CoreGraphics
import Foundation

enum Cat: String, CaseIterable {
    case pixel = "elsa"
    case real = "elsa-realistic"
}

enum Mode: String, CaseIterable {
    case pixel, real, both

    var cats: [Cat] {
        switch self {
        case .pixel: [.pixel]
        case .real: [.real]
        case .both: [.pixel, .real]
        }
    }

    var title: String {
        switch self {
        case .pixel: "픽셀"
        case .real: "리얼"
        case .both: "함께"
        }
    }
}

typealias Reaction = ElsaAction
typealias Pose = ElsaPose
typealias Routine = ElsaRoutine
typealias Chase = ElsaChase

extension CGPoint {
    var point: ElsaPoint { ElsaPoint(x: x, y: y) }
}

extension CGRect {
    var limits: ElsaBounds { ElsaBounds(left: minX, bottom: minY, right: maxX, top: maxY) }
}

extension ElsaPose: Equatable {
    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.row == rhs.row && lhs.column == rhs.column && lhs.mirrored == rhs.mirrored
            && lhs.lift == rhs.lift && lhs.accent == rhs.accent && lhs.sway == rhs.sway
            && lhs.level == rhs.level && lhs.phase == rhs.phase
    }

    init(_ row: Int, _ column: Int) { self = elsaCell(row, column) }
    static func look(_ offset: CGPoint) -> Self { elsaLook(offset.point) }
    func baseline(_ cat: Cat) -> CGFloat { elsaBaseline(self, cat == .pixel) }
}

extension ElsaRoutine {
    mutating func respond(_ action: Reaction = .none, at now: TimeInterval) {
        elsaRespond(&self, action, now)
    }

    mutating func moved(at now: TimeInterval) { elsaMoved(&self, now) }
    func resting(at now: TimeInterval) -> Bool { elsaResting(self, now) }

    func pose(for cat: Cat, at now: TimeInterval, offset: CGPoint, run: Pose? = nil,
              second: Bool = false, reduced: Bool = false) -> Pose {
        elsaPose(self, cat == .pixel, now, offset.point, run ?? Pose(), second, reduced)
    }
}

extension ElsaChase {
    var center: CGPoint? { placed ? CGPoint(x: position.x, y: position.y) : nil }
    var run: Pose? { gait.row == 0 ? nil : gait }

    static func span(height: CGFloat, count: Int) -> CGFloat { elsaSpan(height, count) }

    mutating func follow(_ pointer: CGPoint, in screen: CGRect, height: CGFloat, count: Int,
                         dt: TimeInterval, reduced: Bool = false) {
        elsaFollow(&self, pointer.point, screen.limits, height, count, dt, reduced)
    }

    mutating func move(to target: CGPoint, height: CGFloat, dt: TimeInterval, reduced: Bool) {
        elsaMove(&self, target.point, height, dt, reduced)
    }
}
