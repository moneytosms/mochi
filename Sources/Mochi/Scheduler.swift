import AppKit
import Combine

/// One break shown to the user. Several due kinds can merge into one
/// (e.g. stretch + move together), so a plan holds a list of kinds.
struct BreakPlan: Equatable {
    var kinds: [BreakKind]

    var primary: BreakKind { kinds.max(by: { $0.priority < $1.priority }) ?? .eye }

    var title: String {
        if kinds.contains(.stretch) && kinds.contains(.move) { return "Stretch & move" }
        return primary.title
    }
}

enum BreakOutcome { case completed, skipped, snoozed }

enum SchedulerState: Equatable {
    case running
    case paused(until: Date?)
    case waiting(reason: String)            // due, but you're busy
    case warning(BreakPlan, secondsLeft: Int)
    case finishing(BreakPlan)               // waiting for a pause in typing
    case onBreak(BreakPlan)
}

/// Counts screen time per break kind and decides when to show what.
final class Scheduler: ObservableObject {
    static let shared = Scheduler()

    @Published private(set) var elapsed: [BreakKind: TimeInterval] = [:]
    @Published private(set) var state: SchedulerState = .running
    @Published private(set) var snoozesUsed = 0
    @Published private(set) var breaksToday = 0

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

    private init() {
        for k in BreakKind.allCases { elapsed[k] = 0 }
        loadStats()
    }

    // MARK: Lifecycle

    func start() {
        guard timer == nil else { return }
        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.tick() }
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
    }

    private func wentAway() {
        if awaySince == nil { awaySince = Date() }
    }

    private func cameBack() {
        guard let since = awaySince else { return }
        awaySince = nil
        let away = Date().timeIntervalSince(since)
        if settings.naturalBreaks {
            for k in BreakKind.allCases where away >= Double(max(settings.duration(k), 60)) { elapsed[k] = 0 }
        }
        cancelPending()
    }

    // MARK: Ticking

    private func tick() {
        rollStatsIfNeeded()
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

        let idle = monitor.idleSeconds
        if idle >= awayThreshold {
            if settings.naturalBreaks {
                for k in BreakKind.allCases where idle >= Double(max(settings.duration(k), Int(awayThreshold))) {
                    elapsed[k] = 0
                }
            }
            cancelPending()
            return
        }

        for k in BreakKind.allCases where settings.isEnabled(k) {
            elapsed[k, default: 0] += 1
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

    func remaining(_ k: BreakKind) -> TimeInterval {
        max(0, settings.interval(k) - (elapsed[k] ?? 0))
    }

    func progress(_ k: BreakKind) -> Double {
        let total = settings.interval(k)
        guard total > 0 else { return 0 }
        return min(1, (elapsed[k] ?? 0) / total)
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
            for k in [BreakKind.stretch, .move] where settings.isEnabled(k) && remaining(k) <= mergeWindow {
                kinds.insert(k)
            }
            kinds.remove(.eye) // longer breaks rest your eyes too
        }
        return BreakPlan(kinds: [BreakKind.stretch, .move, .eye].filter { kinds.contains($0) })
    }

    private func announce(_ plan: BreakPlan) {
        if let reason = busyReason(force: true) {
            state = .waiting(reason: reason)
            return
        }
        if settings.warningSeconds > 0 {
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
        if case .paused = state { stateBeforeBreak = state } else { stateBeforeBreak = nil }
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
            for k in plan.kinds { elapsed[k] = 0 }
            elapsed[.eye] = 0
            snoozesUsed = 0
            if outcome == .completed {
                breaksToday += 1
                saveStats()
                if settings.playSounds { NSSound(named: "Glass")?.play() }
            }
        case .snoozed:
            snooze(plan)
        }
        state = stateBeforeBreak ?? .running
        stateBeforeBreak = nil
    }

    private func snooze(_ plan: BreakPlan) {
        let back = TimeInterval(settings.snoozeMinutes * 60)
        for k in plan.kinds { elapsed[k] = max(0, settings.interval(k) - back) }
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
    }

    func resume() {
        resetAll()
        state = .running
    }

    func resetAll() {
        for k in BreakKind.allCases { elapsed[k] = 0 }
        snoozesUsed = 0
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

    var menuBarText: String? {
        switch state {
        case .running, .waiting:
            return nextBreak.map { formatShort($0.remaining) }
        case .warning(_, let left):
            return "\(left)s"
        default:
            return nil
        }
    }

    // MARK: Daily count

    private func loadStats() {
        let d = UserDefaults.standard
        let day = Calendar.current.startOfDay(for: Date()).timeIntervalSince1970
        breaksToday = d.double(forKey: "statsDay") == day ? d.integer(forKey: "statsCount") : 0
    }

    private func saveStats() {
        let d = UserDefaults.standard
        d.set(Calendar.current.startOfDay(for: Date()).timeIntervalSince1970, forKey: "statsDay")
        d.set(breaksToday, forKey: "statsCount")
    }

    private func rollStatsIfNeeded() {
        let day = Calendar.current.startOfDay(for: Date()).timeIntervalSince1970
        if breaksToday > 0 && UserDefaults.standard.double(forKey: "statsDay") != day {
            breaksToday = 0
        }
    }
}
