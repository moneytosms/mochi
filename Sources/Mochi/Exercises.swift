import SwiftUI

/// A seated figure's pose, front view. Angles are degrees.
/// Arms: 0 = hanging down, 90 = straight out to the side, 180 = straight up.
/// Elbow bends the forearm relative to the upper arm (positive curls inward/up).
struct Pose {
    var lean = 0.0          // side bend, + leans to screen right
    var twist = 0.0         // torso rotation, -1...1
    var headTilt = 0.0      // ear toward shoulder
    var headTurn = 0.0      // look left/right, -1...1
    var headNod = 0.0       // + tucks chin, - looks up
    var shoulderLift = 0.0  // 0...1 shrug
    var shoulderBack = 0.0  // 0...1 blades squeezed
    var lArm = 8.0
    var lElbow = -40.0
    var rArm = 8.0
    var rElbow = -40.0

    static let rest = Pose()

    static func mix(_ a: Pose, _ b: Pose, _ t: Double) -> Pose {
        func m(_ x: Double, _ y: Double) -> Double { x + (y - x) * t }
        return Pose(
            lean: m(a.lean, b.lean), twist: m(a.twist, b.twist),
            headTilt: m(a.headTilt, b.headTilt), headTurn: m(a.headTurn, b.headTurn),
            headNod: m(a.headNod, b.headNod), shoulderLift: m(a.shoulderLift, b.shoulderLift),
            shoulderBack: m(a.shoulderBack, b.shoulderBack),
            lArm: m(a.lArm, b.lArm), lElbow: m(a.lElbow, b.lElbow),
            rArm: m(a.rArm, b.rArm), rElbow: m(a.rElbow, b.rElbow)
        )
    }
}

struct Exercise: Identifiable {
    let id: String
    let name: String
    let focus: String
    let instruction: String
    let cue: String
    /// Seconds for one loop of the animation.
    let period: Double
    /// Keyframes over one loop, times from 0 to 1.
    let keys: [(Double, Pose)]

    func pose(at time: Double) -> Pose {
        let u = time.truncatingRemainder(dividingBy: period) / period
        for i in 0..<(keys.count - 1) {
            let (t0, p0) = keys[i]
            let (t1, p1) = keys[i + 1]
            if u >= t0 && u <= t1 {
                let x = t1 > t0 ? (u - t0) / (t1 - t0) : 0
                let eased = x * x * (3 - 2 * x)
                return Pose.mix(p0, p1, eased)
            }
        }
        return keys.last?.1 ?? .rest
    }
}

extension Exercise {
    private static func p(_ edit: (inout Pose) -> Void) -> Pose {
        var pose = Pose()
        edit(&pose)
        return pose
    }

    /// Gentle, seated desk exercises for neck, shoulders, posture and back.
    static let catalog: [Exercise] = [
        Exercise(
            id: "neck-tilt", name: "Side neck stretch", focus: "Neck",
            instruction: "Slowly drop one ear toward your shoulder. Keep both shoulders soft and down, then switch sides.",
            cue: "About 15 s each side", period: 14,
            keys: [
                (0, .rest),
                (0.12, p { $0.headTilt = -26 }),
                (0.45, p { $0.headTilt = -26 }),
                (0.55, .rest),
                (0.67, p { $0.headTilt = 26 }),
                (0.95, p { $0.headTilt = 26 }),
                (1, .rest),
            ]
        ),
        Exercise(
            id: "neck-turn", name: "Look over your shoulder", focus: "Neck",
            instruction: "Sit tall and slowly turn your head to look over one shoulder. Pause, come back to center, then turn the other way.",
            cue: "5 slow turns each side", period: 8,
            keys: [
                (0, .rest),
                (0.2, p { $0.headTurn = -1 }),
                (0.4, p { $0.headTurn = -1 }),
                (0.5, .rest),
                (0.7, p { $0.headTurn = 1 }),
                (0.9, p { $0.headTurn = 1 }),
                (1, .rest),
            ]
        ),
        Exercise(
            id: "chin-tuck", name: "Chin tucks", focus: "Posture",
            instruction: "Keep your eyes level and glide your chin straight back, like making a double chin. Hold, then release.",
            cue: "8 reps, hold 3 s each", period: 5,
            keys: [
                (0, .rest),
                (0.3, p { $0.headNod = 1 }),
                (0.7, p { $0.headNod = 1 }),
                (1, .rest),
            ]
        ),
        Exercise(
            id: "shoulder-rolls", name: "Shoulder rolls", focus: "Shoulders",
            instruction: "Lift your shoulders up toward your ears, roll them back, then let them drop down. Nice and slow.",
            cue: "10 rolls backwards", period: 3.2,
            keys: [
                (0, .rest),
                (0.3, p { $0.shoulderLift = 1 }),
                (0.55, p { $0.shoulderLift = 0.6; $0.shoulderBack = 1 }),
                (0.8, p { $0.shoulderBack = 0.4 }),
                (1, .rest),
            ]
        ),
        Exercise(
            id: "blade-squeeze", name: "Shoulder blade squeeze", focus: "Posture",
            instruction: "Raise your arms into a W, then pull your elbows down and back, squeezing your shoulder blades together. Chest proud.",
            cue: "Hold 5 s, repeat 5 times", period: 7,
            keys: [
                (0, .rest),
                (0.25, p { $0.lArm = 60; $0.lElbow = 95; $0.rArm = 60; $0.rElbow = 95; $0.shoulderBack = 1; $0.headNod = 0.2 }),
                (0.7, p { $0.lArm = 60; $0.lElbow = 95; $0.rArm = 60; $0.rElbow = 95; $0.shoulderBack = 1; $0.headNod = 0.2 }),
                (1, .rest),
            ]
        ),
        Exercise(
            id: "overhead-reach", name: "Overhead reach", focus: "Back",
            instruction: "Interlace your fingers and push your palms up toward the ceiling. Grow tall through your spine and breathe.",
            cue: "Hold 10 s, repeat 3 times", period: 6,
            keys: [
                (0, .rest),
                (0.3, p { $0.lArm = 165; $0.lElbow = 60; $0.rArm = 165; $0.rElbow = 60; $0.shoulderLift = 0.3; $0.headNod = -0.2 }),
                (0.75, p { $0.lArm = 165; $0.lElbow = 60; $0.rArm = 165; $0.rElbow = 60; $0.shoulderLift = 0.3; $0.headNod = -0.2 }),
                (1, .rest),
            ]
        ),
        Exercise(
            id: "side-bend", name: "Seated side bend", focus: "Back",
            instruction: "Reach one arm up and over your head and lean gently to the opposite side. Feel the stretch along your ribs, then switch.",
            cue: "About 15 s each side", period: 12,
            keys: [
                (0, .rest),
                (0.15, p { $0.rArm = 160; $0.rElbow = 45; $0.lean = -14; $0.headTilt = -6 }),
                (0.45, p { $0.rArm = 160; $0.rElbow = 45; $0.lean = -14; $0.headTilt = -6 }),
                (0.55, .rest),
                (0.65, p { $0.lArm = 160; $0.lElbow = 45; $0.lean = 14; $0.headTilt = 6 }),
                (0.95, p { $0.lArm = 160; $0.lElbow = 45; $0.lean = 14; $0.headTilt = 6 }),
                (1, .rest),
            ]
        ),
        Exercise(
            id: "seated-twist", name: "Seated twist", focus: "Back",
            instruction: "Sit tall, then rotate your chest and look behind you. Hold the chair lightly to deepen it. Switch sides.",
            cue: "About 15 s each side", period: 12,
            keys: [
                (0, .rest),
                (0.15, p { $0.twist = -1; $0.headTurn = -1; $0.lArm = 30; $0.lElbow = 15; $0.rArm = 15; $0.rElbow = -75 }),
                (0.45, p { $0.twist = -1; $0.headTurn = -1; $0.lArm = 30; $0.lElbow = 15; $0.rArm = 15; $0.rElbow = -75 }),
                (0.55, .rest),
                (0.65, p { $0.twist = 1; $0.headTurn = 1; $0.rArm = 30; $0.rElbow = 15; $0.lArm = 15; $0.lElbow = -75 }),
                (0.95, p { $0.twist = 1; $0.headTurn = 1; $0.rArm = 30; $0.rElbow = 15; $0.lArm = 15; $0.lElbow = -75 }),
                (1, .rest),
            ]
        ),
        Exercise(
            id: "chest-opener", name: "Chest opener", focus: "Posture",
            instruction: "Rest your hands behind your head. Open your elbows wide and lift your chest, looking slightly up. Breathe in as you open.",
            cue: "6 slow breaths", period: 6,
            keys: [
                (0, p { $0.lArm = 120; $0.lElbow = 140; $0.rArm = 120; $0.rElbow = 140 }),
                (0.35, p { $0.lArm = 140; $0.lElbow = 115; $0.rArm = 140; $0.rElbow = 115; $0.headNod = -0.35; $0.shoulderBack = 0.8 }),
                (0.75, p { $0.lArm = 140; $0.lElbow = 115; $0.rArm = 140; $0.rElbow = 115; $0.headNod = -0.35; $0.shoulderBack = 0.8 }),
                (1, p { $0.lArm = 120; $0.lElbow = 140; $0.rArm = 120; $0.rElbow = 140 }),
            ]
        ),
    ]
}

// MARK: Drawing

/// Animated figure demonstrating an exercise.
struct ExerciseFigure: View {
    let exercise: Exercise
    var animated = true
    @ObservedObject private var settings = Settings.shared

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !animated)) { timeline in
            let t = animated ? timeline.date.timeIntervalSinceReferenceDate : exercise.period * 0.3
            let pose = exercise.pose(at: t)
            let colors = settings.mochiColor
            Canvas { ctx, size in
                FigureRenderer.draw(pose: pose, ctx: &ctx, size: size, colors: colors)
            }
        }
        .aspectRatio(200.0 / 240.0, contentMode: .fit)
    }
}

private func + (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x + b.x, y: a.y + b.y) }
private func - (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x - b.x, y: a.y - b.y) }
private func * (a: CGPoint, k: CGFloat) -> CGPoint { CGPoint(x: a.x * k, y: a.y * k) }
private func rad(_ degrees: Double) -> CGFloat { CGFloat(degrees * .pi / 180) }

enum FigureRenderer {
    static func draw(pose p: Pose, ctx: inout GraphicsContext, size: CGSize, colors: MochiColor) {
        let scale = min(size.width / 200, size.height / 240)
        ctx.translateBy(x: (size.width - 200 * scale) / 2, y: (size.height - 240 * scale) / 2)
        ctx.scaleBy(x: scale, y: scale)

        let chairLight = Color.primary.opacity(0.10)
        let chairDark = Color.primary.opacity(0.2)
        let round = StrokeStyle(lineWidth: 10, lineCap: .round, lineJoin: .round)

        // Chair
        ctx.fill(Path(roundedRect: CGRect(x: 58, y: 80, width: 84, height: 92), cornerRadius: 16), with: .color(chairLight))
        ctx.fill(Path(roundedRect: CGRect(x: 48, y: 162, width: 104, height: 16), cornerRadius: 8), with: .color(chairDark))
        var chairLegs = Path()
        chairLegs.move(to: CGPoint(x: 60, y: 178)); chairLegs.addLine(to: CGPoint(x: 56, y: 232))
        chairLegs.move(to: CGPoint(x: 140, y: 178)); chairLegs.addLine(to: CGPoint(x: 144, y: 232))
        ctx.stroke(chairLegs, with: .color(chairDark), style: StrokeStyle(lineWidth: 6, lineCap: .round))

        let hip = CGPoint(x: 100, y: 164)

        // Legs (seated, front view)
        var legs = Path()
        for side: CGFloat in [-1, 1] {
            legs.move(to: CGPoint(x: hip.x + 12 * side, y: hip.y + 4))
            legs.addLine(to: CGPoint(x: hip.x + 22 * side, y: hip.y + 22))
            legs.addLine(to: CGPoint(x: hip.x + 24 * side, y: hip.y + 62))
        }
        ctx.stroke(legs, with: .color(colors.dark.opacity(0.8)), style: StrokeStyle(lineWidth: 13, lineCap: .round, lineJoin: .round))
        for side: CGFloat in [-1, 1] {
            let foot = CGRect(x: hip.x + 24 * side - 10, y: hip.y + 60, width: 20, height: 9)
            ctx.fill(Path(ellipseIn: foot), with: .color(colors.dark))
        }

        // Torso
        let lean = rad(p.lean)
        let up = CGPoint(x: sin(lean), y: -cos(lean))
        let across = CGPoint(x: cos(lean), y: sin(lean))
        let twist = CGFloat(p.twist)
        let back = CGFloat(p.shoulderBack)
        let lift = CGFloat(p.shoulderLift)

        let torsoTop = hip + up * 66 + CGPoint(x: twist * 4, y: 0)
        let torsoWidth = 32 * (1 - 0.18 * abs(twist)) + back * 2
        var torso = Path()
        torso.move(to: hip + up * 6)
        torso.addLine(to: torsoTop)
        ctx.stroke(torso, with: .color(colors.base), style: StrokeStyle(lineWidth: torsoWidth, lineCap: .round))

        // Shoulders
        let shoulderCenter = torsoTop + up * (lift * 8 - 4)
        let halfWidth = 29 * (1 - 0.3 * abs(twist)) * (1 - 0.12 * back)
        let leftShoulder = shoulderCenter - across * halfWidth
        let rightShoulder = shoulderCenter + across * halfWidth
        var shoulders = Path()
        shoulders.move(to: leftShoulder)
        shoulders.addLine(to: rightShoulder)
        ctx.stroke(shoulders, with: .color(colors.base), style: StrokeStyle(lineWidth: 14, lineCap: .round))

        // Neck
        let neckBase = torsoTop + up * 6
        var neck = Path()
        neck.move(to: torsoTop)
        neck.addLine(to: neckBase)
        ctx.stroke(neck, with: .color(colors.light), style: round)

        // Arms
        func direction(_ degrees: Double, mirror: CGFloat) -> CGPoint {
            let r = rad(degrees)
            let v = CGPoint(x: -sin(r) * mirror, y: cos(r))
            return CGPoint(x: v.x * cos(lean) - v.y * sin(lean), y: v.x * sin(lean) + v.y * cos(lean))
        }
        func arm(from shoulder: CGPoint, angle: Double, elbow: Double, mirror: CGFloat) {
            let elbowPoint = shoulder + direction(angle, mirror: mirror) * 31
            let hand = elbowPoint + direction(angle + elbow, mirror: mirror) * 29
            var path = Path()
            path.move(to: shoulder)
            path.addLine(to: elbowPoint)
            path.addLine(to: hand)
            ctx.stroke(path, with: .color(colors.base), style: round)
            ctx.fill(Path(ellipseIn: CGRect(x: hand.x - 6, y: hand.y - 6, width: 12, height: 12)), with: .color(colors.light))
        }
        arm(from: leftShoulder, angle: p.lArm, elbow: p.lElbow, mirror: 1)
        arm(from: rightShoulder, angle: p.rArm, elbow: p.rElbow, mirror: -1)

        // Head
        let headAngle = rad(p.lean + p.headTilt)
        let headUp = CGPoint(x: sin(headAngle), y: -cos(headAngle))
        let headRight = CGPoint(x: cos(headAngle), y: sin(headAngle))
        let headDown = CGPoint(x: -sin(headAngle), y: cos(headAngle))
        let nod = CGFloat(p.headNod)
        let center = neckBase + headUp * (22 - 5 * max(0, nod))
        let radius: CGFloat = 21

        if nod > 0.25 {
            let chin = center + headDown * 18
            var chinPath = Path()
            chinPath.move(to: chin - headRight * 8)
            chinPath.addQuadCurve(to: chin + headRight * 8, control: chin + headDown * 7)
            ctx.stroke(chinPath, with: .color(colors.dark.opacity(Double(nod) * 0.6)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }

        let headRect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        ctx.fill(Path(ellipseIn: headRect), with: .color(colors.light))
        ctx.stroke(Path(ellipseIn: headRect), with: .color(colors.dark.opacity(0.55)), lineWidth: 2.5)

        // Little sprout on top, for cuteness
        let top = center + headUp * radius
        var sprout = Path()
        sprout.move(to: top)
        sprout.addQuadCurve(to: top + headUp * 9 + headRight * 6, control: top + headUp * 8 - headRight * 2)
        ctx.stroke(sprout, with: .color(colors.dark.opacity(0.7)), style: StrokeStyle(lineWidth: 3, lineCap: .round))

        // Face
        let turn = CGFloat(p.headTurn) * 9 + twist * 5
        let faceY = 1 + nod * 3
        let eyeSpread = 7.5 * (1 - 0.3 * abs(CGFloat(p.headTurn)))
        for side: CGFloat in [-1, 1] {
            let eyeCenter = center + headRight * (turn + side * eyeSpread) + headDown * faceY
            ctx.fill(Path(ellipseIn: CGRect(x: eyeCenter.x - 2.2, y: eyeCenter.y - 3, width: 4.4, height: 6)), with: .color(mochiInk))
            let cheek = center + headRight * (turn + side * (eyeSpread + 5)) + headDown * (faceY + 7)
            ctx.fill(Path(ellipseIn: CGRect(x: cheek.x - 4, y: cheek.y - 2.2, width: 8, height: 4.4)), with: .color(colors.blush.opacity(0.55)))
        }
        let mouthCenter = center + headRight * turn + headDown * (faceY + 8)
        var mouth = Path()
        mouth.move(to: mouthCenter - headRight * 3)
        mouth.addQuadCurve(to: mouthCenter + headRight * 3, control: mouthCenter + headDown * 3)
        ctx.stroke(mouth, with: .color(mochiInk), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
    }
}
