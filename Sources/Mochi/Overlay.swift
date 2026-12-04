import AppKit
import SwiftUI

/// One step of a break: look away, do an exercise, or get up.
enum Segment {
    case eye(Int)
    case exercise(Exercise, Int)
    case move(Int)

    var seconds: Int {
        switch self {
        case .eye(let s), .move(let s): s
        case .exercise(_, let s): s
        }
    }
}

/// Live state of the break on screen.
final class BreakSession: ObservableObject {
    let plan: BreakPlan
    let segments: [Segment]
    let total: Int
    let skipMode: SkipMode
    let skipDelay: Int
    let canSnooze: Bool
    let snoozeMinutes: Int
    /// Something cute Mochi says during this break, if lines are on.
    let line: String?

    @Published private(set) var index = 0
    @Published private(set) var segmentLeft: Int
    @Published private(set) var elapsed = 0

    var onEnd: ((BreakOutcome) -> Void)?
    private var timer: Timer?
    private var ended = false

    init(plan: BreakPlan, canSnooze: Bool, settings: Settings = .shared) {
        self.plan = plan
        let segs = BreakSession.makeSegments(plan: plan, settings: settings)
        self.segments = segs
        self.total = segs.reduce(0) { $0 + $1.seconds }
        self.segmentLeft = segs.first?.seconds ?? 20
        self.skipMode = settings.skipMode
        self.skipDelay = settings.skipDelay
        self.canSnooze = canSnooze
        self.snoozeMinutes = settings.snoozeMinutes
        self.line = settings.mochiLines ? MochiLines.pick(for: plan, streak: Stats.shared.streak) : nil
    }

    static func makeSegments(plan: BreakPlan, settings: Settings) -> [Segment] {
        var segs: [Segment] = []
        if plan.kinds.contains(.stretch) {
            let duration = settings.stretchDuration
            let pool = settings.enabledExercises
            let count = max(1, min(pool.count, duration / 30))
            let each = max(10, duration / count)
            let d = UserDefaults.standard
            var cursor = d.integer(forKey: "exerciseCursor")
            for _ in 0..<count {
                segs.append(.exercise(pool[cursor % pool.count], each))
                cursor += 1
            }
            d.set(cursor % 997, forKey: "exerciseCursor")
        }
        if plan.kinds.contains(.move) {
            segs.append(.move(settings.moveDuration))
        }
        if segs.isEmpty {
            segs.append(.eye(settings.eyeDuration))
        }
        return segs
    }

    var current: Segment { segments[index] }
    var totalLeft: Int { max(0, total - elapsed) }

    var canSkip: Bool {
        switch skipMode {
        case .gentle: true
        case .delayed: elapsed >= skipDelay
        case .strict: false
        }
    }

    func start() {
        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func tick() {
        elapsed += 1
        segmentLeft -= 1
        guard segmentLeft <= 0 else { return }
        if index + 1 < segments.count {
            index += 1
            segmentLeft = segments[index].seconds
            if Settings.shared.playSounds { NSSound(named: "Tink")?.play() }
        } else {
            end(.completed)
        }
    }

    func end(_ outcome: BreakOutcome) {
        guard !ended else { return }
        ended = true
        timer?.invalidate()
        timer = nil
        onEnd?(outcome)
    }
}

/// Mochi's one-liners. Short, a little dry, never preachy.
enum MochiLines {
    static let eye = [
        "Your eyes called. They'd like a window seat.",
        "Find the farthest thing you can see. Say hi to it.",
        "The screen will still be here. Mochi checked.",
        "Blink like nobody's watching.",
        "Twenty feet is about four Mochis stacked. Roughly.",
        "Look at a tree. Trees are very restful. Ask any squirrel.",
    ]
    static let stretch = [
        "Your neck has been doing a question mark impression.",
        "Shoulders have been near your ears since lunch. Let them go.",
        "Sit tall, like there's a string on your head. Mochi has one. It's called a sprout.",
        "Slow is the point. This isn't a speedrun.",
        "Stretching: like refactoring, but for your spine.",
    ]
    static let move = [
        "Water first. Emails can wait.",
        "Go touch some grass. Or at least a window.",
        "Your chair will miss you. Briefly.",
        "Walk somewhere. Anywhere. The kitchen counts.",
        "Legs are not just for holding up the desk.",
    ]

    static func pick(for plan: BreakPlan, streak: Int) -> String {
        if streak >= 3 && Int.random(in: 0..<3) == 0 {
            return "\(streak) breaks in a row. Mochi is so proud it might wobble."
        }
        switch plan.primary {
        case .eye: return eye.randomElement() ?? ""
        case .stretch: return stretch.randomElement() ?? ""
        case .move: return move.randomElement() ?? ""
        }
    }
}

/// Borderless windows need this to receive key presses (Esc).
final class OverlayWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

/// Covers every display with a real blur of whatever is behind it, plus the break UI.
final class OverlayController {
    private var windows: [NSWindow] = []
    private var session: BreakSession?
    private var keyMonitor: Any?
    private var escPresses: [Date] = []
    private var previousApp: NSRunningApplication?

    func present(plan: BreakPlan, canSnooze: Bool, completion: @escaping (BreakOutcome) -> Void) {
        tearDown()
        previousApp = NSWorkspace.shared.frontmostApplication

        let session = BreakSession(plan: plan, canSnooze: canSnooze)
        session.onEnd = { [weak self] outcome in
            self?.dismiss()
            completion(outcome)
        }
        self.session = session

        let mainScreen = NSScreen.main ?? NSScreen.screens.first
        for screen in NSScreen.screens {
            let window = OverlayWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
            window.setFrame(screen.frame, display: false)
            window.level = .screenSaver
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
            window.isOpaque = false
            window.backgroundColor = .clear
            window.hasShadow = false
            window.isReleasedWhenClosed = false
            window.animationBehavior = .none

            let blur = NSVisualEffectView(frame: NSRect(origin: .zero, size: screen.frame.size))
            blur.material = .fullScreenUI
            blur.blendingMode = .behindWindow
            blur.state = .active
            blur.alphaValue = CGFloat(Settings.shared.overlayBlur)
            blur.autoresizingMask = [.width, .height]

            // Blur sits in a container so its opacity (the blur strength) doesn't fade the UI.
            let container = NSView(frame: blur.frame)
            container.autoresizingMask = [.width, .height]
            container.addSubview(blur)

            let host = NSHostingView(rootView: BreakView(session: session, isPrimary: screen == mainScreen))
            host.sizingOptions = []
            host.frame = container.bounds
            host.autoresizingMask = [.width, .height]
            container.addSubview(host)

            window.contentView = container
            window.alphaValue = 0
            window.orderFrontRegardless()
            if screen == mainScreen { window.makeKey() }
            windows.append(window)
        }

        NSApp.activate(ignoringOtherApps: true)
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.6
            for w in windows { w.animator().alphaValue = 1 }
        }

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            self?.handleKey(event)
            return nil
        }
        session.start()
    }

    private func handleKey(_ event: NSEvent) {
        guard event.keyCode == 53, let session else { return } // Esc
        if session.canSkip {
            session.end(.skipped)
            return
        }
        // Emergency exit, even in strict mode: Esc five times within two seconds.
        let now = Date()
        escPresses = escPresses.filter { now.timeIntervalSince($0) < 2 } + [now]
        if escPresses.count >= 5 {
            escPresses.removeAll()
            session.end(.skipped)
        }
    }

    private func dismiss() {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
        let closing = windows
        windows = []
        session = nil
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.45
            for w in closing { w.animator().alphaValue = 0 }
        }, completionHandler: {
            for w in closing { w.orderOut(nil) }
        })
        previousApp?.activate(options: [])
        previousApp = nil
    }

    private func tearDown() {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
        for w in windows { w.orderOut(nil) }
        windows = []
    }
}

/// Small heads-up that floats under the menu bar before a break.
final class WarningPillController {
    private var panel: NSPanel?
    private var generation = 0

    func show() {
        generation += 1
        if panel == nil {
            let p = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 400, height: 76),
                            styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
            p.level = .statusBar
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            p.isOpaque = false
            p.backgroundColor = .clear
            p.hasShadow = false
            p.hidesOnDeactivate = false
            p.isReleasedWhenClosed = false
            p.becomesKeyOnlyIfNeeded = true
            let host = NSHostingView(rootView: WarningPill())
            host.sizingOptions = []
            host.frame = NSRect(x: 0, y: 0, width: 400, height: 76)
            p.contentView = host
            panel = p
        }
        guard let panel, let screen = NSScreen.main else { return }
        let vf = screen.visibleFrame
        panel.setFrameOrigin(NSPoint(x: vf.midX - 200, y: vf.maxY - 76 - 6))
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.3
            panel.animator().alphaValue = 1
        }
    }

    func hide() {
        guard let panel, panel.isVisible else { return }
        generation += 1
        let gen = generation
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.25
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            if self?.generation == gen { panel.orderOut(nil) }
        })
    }
}
