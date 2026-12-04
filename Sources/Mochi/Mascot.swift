import SwiftUI
import AppKit

enum MochiMood { case happy, lookingAway, sleepy, cheering, drinking }

/// Mochi: a soft, wobbly, flat-bottomed blob with sparkly eyes and rosy cheeks.
struct MochiView: View {
    var mood: MochiMood = .happy
    var size: CGFloat = 120
    var animated = true
    @ObservedObject private var settings = Settings.shared

    var body: some View {
        if animated {
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: false)) { timeline in
                MochiBody(mood: mood, size: size, t: timeline.date.timeIntervalSinceReferenceDate, colors: settings.mochiColor)
            }
        } else {
            MochiBody(mood: mood, size: size, t: 0.6, colors: settings.mochiColor)
        }
    }
}

struct MochiBody: View {
    let mood: MochiMood
    let size: CGFloat
    let t: Double
    let colors: MochiColor

    var body: some View {
        let breathe = (sin(t * 1.8) + 1) / 2
        let bounce: CGFloat = mood == .cheering ? -abs(CGFloat(sin(t * 4))) * size * 0.06 : 0
        let phase = t * 1.5

        ZStack {
            Ellipse()
                .fill(Color.black.opacity(0.14))
                .frame(width: size * 0.62, height: size * 0.07)
                .offset(y: size * 0.36)
                .blur(radius: size * 0.02)

            ZStack {
                BlobShape(phase: phase, squish: breathe)
                    .fill(LinearGradient(colors: [colors.light, colors.base], startPoint: .top, endPoint: .bottom))
                BlobShape(phase: phase, squish: breathe)
                    .stroke(colors.dark.opacity(0.35), lineWidth: max(1, size * 0.012))
                Ellipse()
                    .fill(Color.white.opacity(0.6))
                    .frame(width: size * 0.2, height: size * 0.1)
                    .rotationEffect(.degrees(-28))
                    .offset(x: -size * 0.2, y: -size * 0.17)
                MochiFace(mood: mood, size: size, t: t, colors: colors)
                    .offset(y: size * 0.04)
                if mood == .drinking {
                    WaterDrop()
                        .fill(LinearGradient(colors: [Color(hex: 0xCFEFFF), Color(hex: 0x6CC4FF)], startPoint: .top, endPoint: .bottom))
                        .frame(width: size * 0.17, height: size * 0.23)
                        .offset(x: size * 0.42, y: -size * 0.12 + CGFloat(sin(t * 2)) * size * 0.03)
                }
            }
            .offset(y: bounce)
        }
        .frame(width: size, height: size)
    }
}

struct MochiFace: View {
    let mood: MochiMood
    let size: CGFloat
    let t: Double
    let colors: MochiColor

    var body: some View {
        let blink = t.truncatingRemainder(dividingBy: 4.3) < 0.13
        let lookX: CGFloat = mood == .lookingAway ? size * CGFloat(0.05 + 0.02 * sin(t * 0.7)) : 0
        let lookY: CGFloat = mood == .lookingAway ? -size * 0.035 : 0
        let closed = mood == .sleepy || mood == .cheering || blink

        ZStack {
            ForEach([-1.0, 1.0], id: \.self) { side in
                eye(closed: closed)
                    .offset(x: CGFloat(side) * size * 0.14 + lookX, y: -size * 0.01 + lookY)
            }
            ForEach([-1.0, 1.0], id: \.self) { side in
                Ellipse()
                    .fill(colors.blush.opacity(0.5))
                    .frame(width: size * 0.11, height: size * 0.06)
                    .offset(x: CGFloat(side) * size * 0.25 + lookX * 0.5, y: size * 0.07)
            }
            mouth
                .offset(x: lookX * 0.6, y: size * 0.07 + lookY * 0.5)
        }
    }

    @ViewBuilder
    private func eye(closed: Bool) -> some View {
        if closed {
            ArcEye(up: mood == .cheering)
                .stroke(mochiInk, style: StrokeStyle(lineWidth: max(1, size * 0.022), lineCap: .round))
                .frame(width: size * 0.09, height: size * 0.04)
        } else {
            ZStack {
                Ellipse().fill(mochiInk)
                    .frame(width: size * 0.075, height: size * 0.1)
                Circle().fill(Color.white)
                    .frame(width: size * 0.03, height: size * 0.03)
                    .offset(x: -size * 0.012, y: -size * 0.022)
            }
        }
    }

    @ViewBuilder
    private var mouth: some View {
        switch mood {
        case .cheering:
            OpenMouth()
                .fill(mochiInk)
                .frame(width: size * 0.09, height: size * 0.06)
        case .drinking:
            Circle()
                .stroke(mochiInk, lineWidth: max(1, size * 0.018))
                .frame(width: size * 0.035, height: size * 0.035)
        case .sleepy:
            Capsule()
                .fill(mochiInk)
                .frame(width: size * 0.04, height: max(1, size * 0.015))
        default:
            Smile()
                .stroke(mochiInk, style: StrokeStyle(lineWidth: max(1, size * 0.018), lineCap: .round))
                .frame(width: size * 0.07, height: size * 0.03)
        }
    }
}

// MARK: Shapes

struct BlobShape: Shape {
    var phase: Double
    var squish: Double

    func path(in rect: CGRect) -> Path {
        let n = 72
        let cx = rect.midX
        let cy = rect.midY + rect.height * 0.05
        let sq = CGFloat(squish)
        let rx = rect.width * 0.46 * (1 + 0.025 * sq)
        let ry = rect.height * 0.40 * (1 - 0.025 * sq)
        let floorY = ry * 0.62

        var pts: [CGPoint] = []
        pts.reserveCapacity(n)
        for i in 0..<n {
            let a = Double(i) / Double(n) * 2 * .pi
            let wobble = 1 + 0.03 * sin(3 * a + phase) + 0.02 * sin(5 * a - phase * 1.4)
            var x = CGFloat(cos(a) * wobble) * rx
            var y = CGFloat(sin(a) * wobble) * ry
            if y > floorY {
                y = floorY + (y - floorY) * 0.25
                x *= 1.04
            }
            pts.append(CGPoint(x: cx + x, y: cy + y))
        }

        func mid(_ a: CGPoint, _ b: CGPoint) -> CGPoint {
            CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
        }

        var path = Path()
        path.move(to: mid(pts[n - 1], pts[0]))
        for i in 0..<n {
            path.addQuadCurve(to: mid(pts[i], pts[(i + 1) % n]), control: pts[i])
        }
        path.closeSubpath()
        return path
    }
}

/// ∩ when up (happy closed eyes), ∪ otherwise (sleepy / blinking).
struct ArcEye: Shape {
    var up: Bool
    func path(in r: CGRect) -> Path {
        var p = Path()
        if up {
            p.move(to: CGPoint(x: r.minX, y: r.maxY))
            p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.maxY), control: CGPoint(x: r.midX, y: r.minY - r.height))
        } else {
            p.move(to: CGPoint(x: r.minX, y: r.minY))
            p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY), control: CGPoint(x: r.midX, y: r.maxY + r.height))
        }
        return p
    }
}

struct Smile: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY), control: CGPoint(x: r.midX, y: r.maxY + r.height * 0.6))
        return p
    }
}

struct OpenMouth: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.minX, y: r.minY), control: CGPoint(x: r.midX, y: r.maxY + r.height * 0.8))
        p.closeSubpath()
        return p
    }
}

struct WaterDrop: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.midX, y: r.minY))
        p.addCurve(to: CGPoint(x: r.midX, y: r.maxY),
                   control1: CGPoint(x: r.midX + r.width * 0.15, y: r.minY + r.height * 0.3),
                   control2: CGPoint(x: r.maxX + r.width * 0.1, y: r.maxY))
        p.addCurve(to: CGPoint(x: r.midX, y: r.minY),
                   control1: CGPoint(x: r.minX - r.width * 0.1, y: r.maxY),
                   control2: CGPoint(x: r.midX - r.width * 0.15, y: r.minY + r.height * 0.3))
        p.closeSubpath()
        return p
    }
}

// MARK: Menu bar + app icon

enum MochiIcon {
    static let awake = make(sleeping: false)
    static let asleep = make(sleeping: true)

    static func menuBar(sleeping: Bool) -> NSImage { sleeping ? asleep : awake }

    /// Tiny template blob for the menu bar, so it follows light/dark automatically.
    private static func make(sleeping: Bool) -> NSImage {
        let image = NSImage(size: NSSize(width: 19, height: 16), flipped: false) { rect in
            let r = rect.insetBy(dx: 1.5, dy: 1.5)
            let body = NSBezierPath()
            body.move(to: NSPoint(x: r.minX + 2.5, y: r.minY))
            body.line(to: NSPoint(x: r.maxX - 2.5, y: r.minY))
            body.curve(to: NSPoint(x: r.maxX, y: r.minY + 4),
                       controlPoint1: NSPoint(x: r.maxX, y: r.minY),
                       controlPoint2: NSPoint(x: r.maxX, y: r.minY + 2))
            body.curve(to: NSPoint(x: r.midX, y: r.maxY),
                       controlPoint1: NSPoint(x: r.maxX, y: r.maxY - 2),
                       controlPoint2: NSPoint(x: r.maxX - 3.5, y: r.maxY))
            body.curve(to: NSPoint(x: r.minX, y: r.minY + 4),
                       controlPoint1: NSPoint(x: r.minX + 3.5, y: r.maxY),
                       controlPoint2: NSPoint(x: r.minX, y: r.maxY - 2))
            body.curve(to: NSPoint(x: r.minX + 2.5, y: r.minY),
                       controlPoint1: NSPoint(x: r.minX, y: r.minY + 2),
                       controlPoint2: NSPoint(x: r.minX, y: r.minY))
            body.close()
            NSColor.black.setFill()
            body.fill()

            // Punch the face out so it stays a single-color template.
            NSGraphicsContext.current?.compositingOperation = .destinationOut
            let eyeY = r.minY + 5
            if sleeping {
                NSBezierPath(roundedRect: NSRect(x: r.midX - 5, y: eyeY + 1, width: 3.2, height: 1.3), xRadius: 0.6, yRadius: 0.6).fill()
                NSBezierPath(roundedRect: NSRect(x: r.midX + 1.8, y: eyeY + 1, width: 3.2, height: 1.3), xRadius: 0.6, yRadius: 0.6).fill()
            } else {
                NSBezierPath(ovalIn: NSRect(x: r.midX - 4.4, y: eyeY, width: 2.2, height: 3.2)).fill()
                NSBezierPath(ovalIn: NSRect(x: r.midX + 2.2, y: eyeY, width: 2.2, height: 3.2)).fill()
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}

/// The 1024x1024 app icon, rendered at build time by `Mochi --render-icon`.
struct AppIconView: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 185, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: 0xFFF3F8), Color(hex: 0xFFC9DE)], startPoint: .top, endPoint: .bottom))
                .frame(width: 824, height: 824)
                .shadow(color: .black.opacity(0.18), radius: 18, y: 10)
            Circle()
                .fill(Color.white.opacity(0.55))
                .frame(width: 520, height: 520)
                .blur(radius: 60)
                .offset(y: -40)
            MochiBody(mood: .happy, size: 640, t: 0.6, colors: .pink)
                .offset(y: 20)
        }
        .frame(width: 1024, height: 1024)
    }
}

enum IconRenderer {
    @MainActor
    static func render(to path: String) {
        let renderer = ImageRenderer(content: AppIconView())
        renderer.scale = 1
        guard let cg = renderer.cgImage else {
            FileHandle.standardError.write("icon render failed\n".data(using: .utf8)!)
            exit(1)
        }
        let rep = NSBitmapImageRep(cgImage: cg)
        guard let data = rep.representation(using: .png, properties: [:]) else { exit(1) }
        do {
            try data.write(to: URL(fileURLWithPath: path))
        } catch {
            exit(1)
        }
    }
}
