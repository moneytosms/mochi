import AppKit
import Combine

/// One break shown to the user. Kinds due close together merge into one plan.
struct BreakPlan: Equatable {
    var kinds: [BreakKind]

    var primary: BreakKind { kinds.max(by: { $0.priority < $1.priority }) ?? .eye }

    var title: String {
        kinds.contains(.stretch) && kinds.contains(.move) ? "Stretch & move" : primary.title
    }
}

enum BreakOutcome { case completed, skipped, snoozed }

enum SchedulerState: Equatable {
    case running
    case paused(until: Date?)
    case offHours                           // outside work hours
    case waiting(reason: String)            // due, but you're busy
    case warning(BreakPlan, secondsLeft: Int)
    case finishing(BreakPlan)               // waiting for a pause in typing
    case onBreak(BreakPlan)
}

/// Counts screen time per break kind and decides when to show what.
///
/// Ticks once a second, but only publishes when something visible changes
/// (state, or the menu bar text), so views aren't re-rendered every second.
/// Views that show live seconds use their own TimelineView while they're open.
final class Scheduler: ObservableObject {
    static let shared = Scheduler()

    @Published private(set) var state: SchedulerState = .running
    @Published private(set) var barText: String?

    private(set) var elapsed: [BreakKind: TimeInterval] = [.eye: 0, .stretch: 0, .move: 0]
    private(set) var snoozesUsed = 0

    let settings = Settings.shared
    private let monitor = ActivityMonitor.shared
    var overlay: OverlayController?
    var pill: WarningPillController?

    private var timer: Timer?
    private var lastBusyCheck = Date.distantPast
    private var cachedBusy: String?
    private var typingWaitStarted: Date?
    private var awaySince: Date?
    private var stateBeforeBreak: SchedulerState?
    private var observers: [NSObjectProtocol] = []

    /// Breaks due within this window get folded into the current one.
    private let mergeWindow: TimeInterval = 5 * 60
    /// No input for this long means you're away; time stops counting.
    private let awayThreshold: TimeInterval = 120

    private init() {}

    // MARK: Lifecycle

    func start() {
        guard timer == nil else { return }
        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.tick() }
        t.tolerance = 0.2 // lets macOS coalesce wakeups
        RunLoop.main.add(t, forMode: .common)
        timer = t

        let ws = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification] {
            observers.append(ws.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.wentAway() })
        }
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification] {
            observers.append(ws.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.cameBack() })
        }
        let dn = DistributedNotificationCenter.default()
        observers.append(dn.addObserver(forName: Notification.Name("com.apple.screenIsLocked"), object: nil, queue: .main) { [weak self] _ in self?.wentAway() })
        observers.append(dn.addObserver(forName: Notification.Name("com.apple.screenIsUnlocked"), object: nil, queue: .main) { [weak self] _ in self?.cameBack() })
        refreshBarText()
    }

    private func wentAway() {
        if awaySince == nil { awaySince = Date() }
    }

    private func cameBack() {
        guard let since = awaySince else { return }
        awaySince = nil
        resetNaturally(away: Date().timeIntervalSince(since), minimum: 60)
        cancelPending()
    }

    // MARK: Ticking

    private func tick() {
        defer { refreshBarText() }
        if awaySince != nil { return }

        switch state {
        case .onBreak:
            return
        case .paused(let until):
            if let until, Date() >= until { resume() }
            return
        default:
            break
        }

        if !settings.isWorkTime() {
            if state != .offHours {
                pill?.hide()
                resetAll()
                state = .offHours
            }
            return
        }
        if state == .offHours { state = .running }

        let idle = monitor.idleSeconds
        if idle >= awayThreshold {
            resetNaturally(away: idle, minimum: Int(awayThreshold))
            cancelPending()
            return
        }

        for kind in BreakKind.allCases where settings.isEnabled(kind) {
            elapsed[kind, default: 0] += 1
        }

        switch state {
        case .running:
            if let plan = duePlan() { announce(plan) }

        case .waiting:
            guard let plan = duePlan() else { state = .running; return }
            if let reason = busyReason() {
                if state != .waiting(reason: reason) { state = .waiting(reason: reason) }
            } else {
                announce(plan)
            }

        case .warning(let plan, let left):
            if let reason = busyReason() {
                pill?.hide()
                state = .waiting(reason: reason)
            } else if left <= 1 {
                pill?.hide()
                tryBegin(plan)
            } else {
                state = .warning(plan, secondsLeft: left - 1)
            }

        case .finishing(let plan):
            tryBegin(plan)

        default:
            break
        }
    }

    /// Time away long enough for a break counts as that break.
    private func resetNaturally(away: TimeInterval, minimum: Int) {
        guard settings.naturalBreaks else { return }
        for kind in BreakKind.allCases where away >= Double(max(settings.duration(kind), minimum)) {
            elapsed[kind] = 0
        }
    }

    private func cancelPending() {
        switch state {
        case .warning, .waiting, .finishing:
            pill?.hide()
            state = .running
        default:
            break
        }
    }

    private func busyReason(force: Bool = false) -> String? {
        if !force && Date().timeIntervalSince(lastBusyCheck) < 5 { return cachedBusy }
        lastBusyCheck = Date()
        cachedBusy = monitor.busyReason(settings)
        return cachedBusy
    }

    // MARK: Deciding

    func remaining(_ kind: BreakKind) -> TimeInterval {
        max(0, settings.interval(kind) - (elapsed[kind] ?? 0))
    }

    func progress(_ kind: BreakKind) -> Double {
        let total = settings.interval(kind)
        return total > 0 ? min(1, (elapsed[kind] ?? 0) / total) : 0
    }

    private var enabledKinds: [BreakKind] { BreakKind.allCases.filter { settings.isEnabled($0) } }

    var nextBreak: (kind: BreakKind, remaining: TimeInterval)? {
        enabledKinds
            .map { (kind: $0, remaining: remaining($0)) }
            .min { a, b in a.remaining == b.remaining ? a.kind.priority > b.kind.priority : a.remaining < b.remaining }
    }

    private func duePlan() -> BreakPlan? {
        let due = enabledKinds.filter { remaining($0) <= 0 }
        guard !due.isEmpty else { return nil }
        var kinds = Set(due)
        if kinds.contains(.stretch) || kinds.contains(.move) {
            for kind in [BreakKind.stretch, .move] where settings.isEnabled(kind) && remaining(kind) <= mergeWindow {
                kinds.insert(kind)
            }
            kinds.remove(.eye) // longer breaks rest your eyes too
        }
        return BreakPlan(kinds: [BreakKind.stretch, .move, .eye].filter { kinds.contains($0) })
    }

    private func announce(_ plan: BreakPlan) {
        if let reason = busyReason(force: true) {
            state = .waiting(reason: reason)
        } else if settings.warningSeconds > 0 {
            state = .warning(plan, secondsLeft: settings.warningSeconds)
            pill?.show()
        } else {
            tryBegin(plan)
        }
    }

    private func tryBegin(_ plan: BreakPlan) {
        if settings.waitForTyping && monitor.secondsSinceKeyDown < 1.5 {
            if typingWaitStarted == nil { typingWaitStarted = Date() }
            if let started = typingWaitStarted, Date().timeIntervalSince(started) < 15 {
                state = .finishing(plan)
                return
            }
        }
        typingWaitStarted = nil
        begin(plan)
    }

    // MARK: Breaks

    func begin(_ plan: BreakPlan) {
        if case .onBreak = state { return }
        pill?.hide()
        switch state {
        case .paused, .offHours: stateBeforeBreak = state
        default: stateBeforeBreak = nil
        }
        state = .onBreak(plan)
        if settings.playSounds { NSSound(named: "Pop")?.play() }
        guard let overlay else { finish(plan, .completed); return }
        overlay.present(plan: plan, canSnooze: canSnooze) { [weak self] outcome in
            self?.finish(plan, outcome)
        }
    }

    private func finish(_ plan: BreakPlan, _ outcome: BreakOutcome) {
        switch outcome {
        case .completed, .skipped:
            for kind in plan.kinds { elapsed[kind] = 0 }
            elapsed[.eye] = 0
            snoozesUsed = 0
            Stats.shared.recordBreak(completed: outcome == .completed)
            if outcome == .completed && settings.playSounds { NSSound(named: "Glass")?.play() }
        case .snoozed:
            snooze(plan)
        }
        state = stateBeforeBreak ?? .running
        stateBeforeBreak = nil
        refreshBarText()
    }

    private func snooze(_ plan: BreakPlan) {
        let back = TimeInterval(settings.snoozeMinutes * 60)
        for kind in plan.kinds { elapsed[kind] = max(0, settings.interval(kind) - back) }
        snoozesUsed += 1
    }

    var canSnooze: Bool { snoozesUsed < settings.maxSnoozes }

    // MARK: User actions

    func startNow() {
        if case .warning(let plan, _) = state { begin(plan) }
    }

    func snoozeWarning() {
        guard case .warning(let plan, _) = state, canSnooze else { return }
        pill?.hide()
        snooze(plan)
        state = .running
    }

    func breakNow(_ kind: BreakKind) {
        begin(BreakPlan(kinds: [kind]))
    }

    func pause(minutes: Int?) {
        pill?.hide()
        state = .paused(until: minutes.map { Date().addingTimeInterval(TimeInterval($0 * 60)) })
        refreshBarText()
    }

    func resume() {
        resetAll()
        state = .running
        refreshBarText()
    }

    func resetAll() {
        for kind in BreakKind.allCases { elapsed[kind] = 0 }
        snoozesUsed = 0
        refreshBarText()
    }

    /// Paused or off duty: Mochi is asleep.
    var isResting: Bool {
        switch state {
        case .paused, .offHours: true
        default: false
        }
    }

    var isPaused: Bool {
        if case .paused = state { return true }
        return false
    }

    // MARK: Text for the UI

    var statusText: String {
        switch state {
        case .running:
            if let next = nextBreak { return "\(next.kind.title) in \(formatShort(next.remaining))" }
            return "All breaks are off"
        case .paused(let until):
            if let until { return "Napping until \(until.formatted(date: .omitted, time: .shortened))" }
            return "Napping until you wake me"
        case .offHours:
            return "Off duty. Back at \(formatTimeOfDay(settings.workStart))"
        case .waiting(let reason):
            return "Holding your break. \(reason)."
        case .warning(let plan, let left):
            return "\(plan.title) in \(left)s"
        case .finishing:
            return "Waiting for you to finish typing"
        case .onBreak(let plan):
            return "\(plan.title) in progress"
        }
    }

    private func refreshBarText() {
        let text: String?
        switch state {
        case .running, .waiting:
            text = nextBreak.map { formatShort($0.remaining) }
        case .warning(_, let left):
            text = "\(left)s"
        default:
            text = nil
        }
        if text != barText { barText = text }
    }
}
