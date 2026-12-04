import AppKit
import SwiftUI

enum SkipMode: String, CaseIterable, Identifiable {
    case gentle, delayed, strict
    var id: String { rawValue }
}

enum BreakKind: String, CaseIterable, Identifiable {
    case eye, stretch, move
    var id: String { rawValue }

    var title: String {
        switch self {
        case .eye: "Eye break"
        case .stretch: "Stretch break"
        case .move: "Move break"
        }
    }

    var shortTitle: String {
        switch self {
        case .eye: "Eyes"
        case .stretch: "Stretch"
        case .move: "Move"
        }
    }

    var symbol: String {
        switch self {
        case .eye: "eye"
        case .stretch: "figure.cooldown"
        case .move: "figure.walk"
        }
    }

    /// Bigger breaks win when several are due together.
    var priority: Int {
        switch self {
        case .eye: 0
        case .stretch: 1
        case .move: 2
        }
    }
}

/// Breathing patterns for the eye-break guide. Phases are (label, seconds, inhale scale).
enum BreathPattern: String, CaseIterable, Identifiable {
    case calm, box, relax
    var id: String { rawValue }

    var name: String {
        switch self {
        case .calm: "Calm 4-6"
        case .box: "Box 4-4-4-4"
        case .relax: "Relax 4-7-8"
        }
    }

    var phases: [(label: String, seconds: Double, scale: Double)] {
        switch self {
        case .calm: [("Breathe in", 4, 1), ("Breathe out", 6, 0)]
        case .box: [("Breathe in", 4, 1), ("Hold", 4, 1), ("Breathe out", 4, 0), ("Hold", 4, 0)]
        case .relax: [("Breathe in", 4, 1), ("Hold", 7, 1), ("Breathe out", 8, 0)]
        }
    }
}

/// Every preference, persisted to UserDefaults as it changes.
final class Settings: ObservableObject {
    static let shared = Settings()

    /// Common guidance: the 20-20-20 rule for eyes, break up sitting at least
    /// every 30 minutes, and a couple of minutes of neck and posture work each hour.
    static let recommended: [String: Any] = [
        "eyeEnabled": true, "eyeInterval": 20, "eyeDuration": 20,
        "stretchEnabled": true, "stretchInterval": 60, "stretchDuration": 120,
        "moveEnabled": true, "moveInterval": 30, "moveDuration": 180,
    ]

    private static let defaults: [String: Any] = recommended.merging([
        "skipMode": SkipMode.delayed.rawValue, "skipDelay": 5,
        "snoozeMinutes": 5, "maxSnoozes": 2, "warningSeconds": 20,
        "playSounds": true, "naturalBreaks": true, "showCountdown": true, "showInDock": true,
        "pauseForCamera": true, "pauseForMic": true, "pauseForVideo": true,
        "pauseForFullscreen": false, "waitForTyping": true,
        "excludedBundleIDs": ["us.zoom.xos", "com.apple.FaceTime", "com.microsoft.teams2",
                              "com.microsoft.teams", "com.cisco.webexmeetingsapp"],
        "ignoredProcesses": ["caffeinate", "Amphetamine", "KeepingYouAwake", "Lungo", "Theine", "powerd", "Mochi"],
        "disabledExercises": [String](),
        "mochiColor": MochiColor.pink.rawValue,
        "overlayBlur": 1.0, "overlayDim": 0.2, "overlayTint": true, "overlayBubbles": true,
        "breathingGuide": true, "breathPattern": BreathPattern.calm.rawValue, "mochiLines": true, "waterEnabled": true, "waterGoal": 8,
        "workHoursEnabled": false, "workStart": 9 * 60, "workEnd": 18 * 60, "workDays": [2, 3, 4, 5, 6],
    ]) { current, _ in current }

    private let store = UserDefaults.standard

    // Breaks
    @Published var eyeEnabled: Bool { didSet { save(eyeEnabled, "eyeEnabled") } }
    @Published var eyeInterval: Int { didSet { save(eyeInterval, "eyeInterval") } }
    @Published var eyeDuration: Int { didSet { save(eyeDuration, "eyeDuration") } }
    @Published var stretchEnabled: Bool { didSet { save(stretchEnabled, "stretchEnabled") } }
    @Published var stretchInterval: Int { didSet { save(stretchInterval, "stretchInterval") } }
    @Published var stretchDuration: Int { didSet { save(stretchDuration, "stretchDuration") } }
    @Published var moveEnabled: Bool { didSet { save(moveEnabled, "moveEnabled") } }
    @Published var moveInterval: Int { didSet { save(moveInterval, "moveInterval") } }
    @Published var moveDuration: Int { didSet { save(moveDuration, "moveDuration") } }

    // Behavior
    @Published var skipMode: SkipMode { didSet { save(skipMode.rawValue, "skipMode") } }
    @Published var skipDelay: Int { didSet { save(skipDelay, "skipDelay") } }
    @Published var snoozeMinutes: Int { didSet { save(snoozeMinutes, "snoozeMinutes") } }
    @Published var maxSnoozes: Int { didSet { save(maxSnoozes, "maxSnoozes") } }
    @Published var warningSeconds: Int { didSet { save(warningSeconds, "warningSeconds") } }
    @Published var playSounds: Bool { didSet { save(playSounds, "playSounds") } }
    @Published var naturalBreaks: Bool { didSet { save(naturalBreaks, "naturalBreaks") } }

    // Smart pause
    @Published var pauseForCamera: Bool { didSet { save(pauseForCamera, "pauseForCamera") } }
    @Published var pauseForMic: Bool { didSet { save(pauseForMic, "pauseForMic") } }
    @Published var pauseForVideo: Bool { didSet { save(pauseForVideo, "pauseForVideo") } }
    @Published var pauseForFullscreen: Bool { didSet { save(pauseForFullscreen, "pauseForFullscreen") } }
    @Published var waitForTyping: Bool { didSet { save(waitForTyping, "waitForTyping") } }
    @Published var excludedBundleIDs: [String] { didSet { save(excludedBundleIDs, "excludedBundleIDs") } }
    @Published var ignoredProcesses: [String] { didSet { save(ignoredProcesses, "ignoredProcesses") } }

    // Work hours (minutes after midnight; weekdays use Calendar numbering, 1 = Sunday)
    @Published var workHoursEnabled: Bool { didSet { save(workHoursEnabled, "workHoursEnabled") } }
    @Published var workStart: Int { didSet { save(workStart, "workStart") } }
    @Published var workEnd: Int { didSet { save(workEnd, "workEnd") } }
    @Published var workDays: [Int] { didSet { save(workDays, "workDays") } }

    // Extras
    @Published var disabledExercises: [String] { didSet { save(disabledExercises, "disabledExercises") } }
    @Published var breathingGuide: Bool { didSet { save(breathingGuide, "breathingGuide") } }
    @Published var breathPattern: BreathPattern { didSet { save(breathPattern.rawValue, "breathPattern") } }
    @Published var mochiLines: Bool { didSet { save(mochiLines, "mochiLines") } }
    @Published var waterEnabled: Bool { didSet { save(waterEnabled, "waterEnabled") } }
    @Published var waterGoal: Int { didSet { save(waterGoal, "waterGoal") } }

    // Look
    @Published var mochiColor: MochiColor { didSet { save(mochiColor.rawValue, "mochiColor") } }
    @Published var showCountdown: Bool { didSet { save(showCountdown, "showCountdown") } }
    @Published var overlayBlur: Double { didSet { save(overlayBlur, "overlayBlur") } }
    @Published var overlayDim: Double { didSet { save(overlayDim, "overlayDim") } }
    @Published var overlayTint: Bool { didSet { save(overlayTint, "overlayTint") } }
    @Published var overlayBubbles: Bool { didSet { save(overlayBubbles, "overlayBubbles") } }
    @Published var showInDock: Bool {
        didSet {
            save(showInDock, "showInDock")
            applyDockPolicy()
        }
    }

    var hasLaunchedBefore: Bool {
        get { store.bool(forKey: "hasLaunchedBefore") }
        set { store.set(newValue, forKey: "hasLaunchedBefore") }
    }

    private init() {
        UserDefaults.standard.register(defaults: Settings.defaults)
        func load<T>(_ key: String) -> T {
            (UserDefaults.standard.object(forKey: key) as? T) ?? (Settings.defaults[key] as! T)
        }

        _eyeEnabled = Published(initialValue: load("eyeEnabled"))
        _eyeInterval = Published(initialValue: load("eyeInterval"))
        _eyeDuration = Published(initialValue: load("eyeDuration"))
        _stretchEnabled = Published(initialValue: load("stretchEnabled"))
        _stretchInterval = Published(initialValue: load("stretchInterval"))
        _stretchDuration = Published(initialValue: load("stretchDuration"))
        _moveEnabled = Published(initialValue: load("moveEnabled"))
        _moveInterval = Published(initialValue: load("moveInterval"))
        _moveDuration = Published(initialValue: load("moveDuration"))

        _skipMode = Published(initialValue: SkipMode(rawValue: load("skipMode")) ?? .delayed)
        _skipDelay = Published(initialValue: load("skipDelay"))
        _snoozeMinutes = Published(initialValue: load("snoozeMinutes"))
        _maxSnoozes = Published(initialValue: load("maxSnoozes"))
        _warningSeconds = Published(initialValue: load("warningSeconds"))
        _playSounds = Published(initialValue: load("playSounds"))
        _naturalBreaks = Published(initialValue: load("naturalBreaks"))

        _pauseForCamera = Published(initialValue: load("pauseForCamera"))
        _pauseForMic = Published(initialValue: load("pauseForMic"))
        _pauseForVideo = Published(initialValue: load("pauseForVideo"))
        _pauseForFullscreen = Published(initialValue: load("pauseForFullscreen"))
        _waitForTyping = Published(initialValue: load("waitForTyping"))
        _excludedBundleIDs = Published(initialValue: load("excludedBundleIDs"))
        _ignoredProcesses = Published(initialValue: load("ignoredProcesses"))

        _workHoursEnabled = Published(initialValue: load("workHoursEnabled"))
        _workStart = Published(initialValue: load("workStart"))
        _workEnd = Published(initialValue: load("workEnd"))
        _workDays = Published(initialValue: load("workDays"))

        _disabledExercises = Published(initialValue: load("disabledExercises"))
        _breathingGuide = Published(initialValue: load("breathingGuide"))
        _breathPattern = Published(initialValue: BreathPattern(rawValue: load("breathPattern")) ?? .calm)
        _mochiLines = Published(initialValue: load("mochiLines"))
        _waterEnabled = Published(initialValue: load("waterEnabled"))
        _waterGoal = Published(initialValue: load("waterGoal"))

        _mochiColor = Published(initialValue: MochiColor(rawValue: load("mochiColor")) ?? .pink)
        _showCountdown = Published(initialValue: load("showCountdown"))
        _overlayBlur = Published(initialValue: load("overlayBlur"))
        _overlayDim = Published(initialValue: load("overlayDim"))
        _overlayTint = Published(initialValue: load("overlayTint"))
        _overlayBubbles = Published(initialValue: load("overlayBubbles"))
        _showInDock = Published(initialValue: load("showInDock"))
    }

    private func save(_ value: Any, _ key: String) {
        store.set(value, forKey: key)
    }

    // MARK: Helpers

    func resetToRecommended() {
        eyeEnabled = true; eyeInterval = 20; eyeDuration = 20
        stretchEnabled = true; stretchInterval = 60; stretchDuration = 120
        moveEnabled = true; moveInterval = 30; moveDuration = 180
    }

    /// Regular app (Dock + Cmd-Tab) or menu-bar-only.
    func applyDockPolicy() {
        NSApp.setActivationPolicy(showInDock ? .regular : .accessory)
        // Switching policy can push our windows behind other apps; bring Settings back.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            NSApp.activate(ignoringOtherApps: true)
            SettingsWindowController.shared.bringToFrontIfOpen()
        }
    }

    func isEnabled(_ kind: BreakKind) -> Bool {
        switch kind {
        case .eye: eyeEnabled
        case .stretch: stretchEnabled
        case .move: moveEnabled
        }
    }

    /// Seconds of screen time between breaks.
    func interval(_ kind: BreakKind) -> TimeInterval {
        switch kind {
        case .eye: TimeInterval(eyeInterval * 60)
        case .stretch: TimeInterval(stretchInterval * 60)
        case .move: TimeInterval(moveInterval * 60)
        }
    }

    /// Seconds the break lasts.
    func duration(_ kind: BreakKind) -> Int {
        switch kind {
        case .eye: eyeDuration
        case .stretch: stretchDuration
        case .move: moveDuration
        }
    }

    var enabledExercises: [Exercise] {
        let list = Exercise.catalog.filter { !disabledExercises.contains($0.id) }
        return list.isEmpty ? Exercise.catalog : list
    }

    /// False outside work hours, when those are switched on.
    func isWorkTime(_ date: Date = Date()) -> Bool {
        guard workHoursEnabled else { return true }
        let cal = Calendar.current
        guard workDays.contains(cal.component(.weekday, from: date)) else { return false }
        let parts = cal.dateComponents([.hour, .minute], from: date)
        let minute = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        if workStart <= workEnd { return minute >= workStart && minute < workEnd }
        return minute >= workStart || minute < workEnd // overnight shifts
    }
}

/// "9:00", "17:30" from minutes after midnight.
func formatTimeOfDay(_ minutes: Int) -> String {
    let m = ((minutes % 1440) + 1440) % 1440
    return String(format: "%d:%02d", m / 60, m % 60)
}
