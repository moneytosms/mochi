import Foundation
import SwiftUI

enum SkipMode: String, CaseIterable, Identifiable {
    case gentle, delayed, strict
    var id: String { rawValue }
    var label: String {
        switch self {
        case .gentle: "Skip anytime"
        case .delayed: "Skip after a few seconds"
        case .strict: "No skipping"
        }
    }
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

/// Every preference, persisted to UserDefaults on change.
final class Settings: ObservableObject {
    static let shared = Settings()

    /// Defaults based on common guidance:
    /// eyes: the 20-20-20 rule, move: break up sitting at least every 30 min,
    /// stretch: a couple of minutes of neck and posture work each hour.
    static let recommended: [String: Any] = [
        "eyeEnabled": true, "eyeInterval": 20, "eyeDuration": 20,
        "stretchEnabled": true, "stretchInterval": 60, "stretchDuration": 120,
        "moveEnabled": true, "moveInterval": 30, "moveDuration": 180,
    ]

    static let defaultExcludedApps = [
        "us.zoom.xos", "com.apple.FaceTime", "com.microsoft.teams2",
        "com.microsoft.teams", "com.cisco.webexmeetingsapp",
    ]

    static let defaultIgnoredProcesses = [
        "caffeinate", "Amphetamine", "KeepingYouAwake", "Lungo", "Theine", "powerd", "Mochi",
    ]

    private let d = UserDefaults.standard

    @Published var eyeEnabled: Bool { didSet { d.set(eyeEnabled, forKey: "eyeEnabled") } }
    @Published var eyeInterval: Int { didSet { d.set(eyeInterval, forKey: "eyeInterval") } }
    @Published var eyeDuration: Int { didSet { d.set(eyeDuration, forKey: "eyeDuration") } }

    @Published var stretchEnabled: Bool { didSet { d.set(stretchEnabled, forKey: "stretchEnabled") } }
    @Published var stretchInterval: Int { didSet { d.set(stretchInterval, forKey: "stretchInterval") } }
    @Published var stretchDuration: Int { didSet { d.set(stretchDuration, forKey: "stretchDuration") } }

    @Published var moveEnabled: Bool { didSet { d.set(moveEnabled, forKey: "moveEnabled") } }
    @Published var moveInterval: Int { didSet { d.set(moveInterval, forKey: "moveInterval") } }
    @Published var moveDuration: Int { didSet { d.set(moveDuration, forKey: "moveDuration") } }

    @Published var skipMode: SkipMode { didSet { d.set(skipMode.rawValue, forKey: "skipMode") } }
    @Published var skipDelay: Int { didSet { d.set(skipDelay, forKey: "skipDelay") } }
    @Published var snoozeMinutes: Int { didSet { d.set(snoozeMinutes, forKey: "snoozeMinutes") } }
    @Published var maxSnoozes: Int { didSet { d.set(maxSnoozes, forKey: "maxSnoozes") } }
    @Published var warningSeconds: Int { didSet { d.set(warningSeconds, forKey: "warningSeconds") } }

    @Published var playSounds: Bool { didSet { d.set(playSounds, forKey: "playSounds") } }
    @Published var naturalBreaks: Bool { didSet { d.set(naturalBreaks, forKey: "naturalBreaks") } }
    @Published var showCountdown: Bool { didSet { d.set(showCountdown, forKey: "showCountdown") } }

    @Published var pauseForCamera: Bool { didSet { d.set(pauseForCamera, forKey: "pauseForCamera") } }
    @Published var pauseForMic: Bool { didSet { d.set(pauseForMic, forKey: "pauseForMic") } }
    @Published var pauseForVideo: Bool { didSet { d.set(pauseForVideo, forKey: "pauseForVideo") } }
    @Published var pauseForFullscreen: Bool { didSet { d.set(pauseForFullscreen, forKey: "pauseForFullscreen") } }
    @Published var waitForTyping: Bool { didSet { d.set(waitForTyping, forKey: "waitForTyping") } }

    @Published var excludedBundleIDs: [String] { didSet { d.set(excludedBundleIDs, forKey: "excludedBundleIDs") } }
    @Published var ignoredProcesses: [String] { didSet { d.set(ignoredProcesses, forKey: "ignoredProcesses") } }
    @Published var disabledExercises: [String] { didSet { d.set(disabledExercises, forKey: "disabledExercises") } }
    @Published var mochiColor: MochiColor { didSet { d.set(mochiColor.rawValue, forKey: "mochiColor") } }

    var hasLaunchedBefore: Bool {
        get { d.bool(forKey: "hasLaunchedBefore") }
        set { d.set(newValue, forKey: "hasLaunchedBefore") }
    }

    private init() {
        let d = UserDefaults.standard
        var defaults = Settings.recommended
        let extra: [String: Any] = [
            "skipMode": SkipMode.delayed.rawValue, "skipDelay": 5,
            "snoozeMinutes": 5, "maxSnoozes": 2, "warningSeconds": 20,
            "playSounds": true, "naturalBreaks": true, "showCountdown": true,
            "pauseForCamera": true, "pauseForMic": true, "pauseForVideo": true,
            "pauseForFullscreen": false, "waitForTyping": true,
            "excludedBundleIDs": Settings.defaultExcludedApps,
            "ignoredProcesses": Settings.defaultIgnoredProcesses,
            "disabledExercises": [String](),
            "mochiColor": MochiColor.pink.rawValue,
        ]
        for (k, v) in extra { defaults[k] = v }
        d.register(defaults: defaults)

        _eyeEnabled = Published(initialValue: d.bool(forKey: "eyeEnabled"))
        _eyeInterval = Published(initialValue: d.integer(forKey: "eyeInterval"))
        _eyeDuration = Published(initialValue: d.integer(forKey: "eyeDuration"))
        _stretchEnabled = Published(initialValue: d.bool(forKey: "stretchEnabled"))
        _stretchInterval = Published(initialValue: d.integer(forKey: "stretchInterval"))
        _stretchDuration = Published(initialValue: d.integer(forKey: "stretchDuration"))
        _moveEnabled = Published(initialValue: d.bool(forKey: "moveEnabled"))
        _moveInterval = Published(initialValue: d.integer(forKey: "moveInterval"))
        _moveDuration = Published(initialValue: d.integer(forKey: "moveDuration"))
        _skipMode = Published(initialValue: SkipMode(rawValue: d.string(forKey: "skipMode") ?? "") ?? .delayed)
        _skipDelay = Published(initialValue: d.integer(forKey: "skipDelay"))
        _snoozeMinutes = Published(initialValue: d.integer(forKey: "snoozeMinutes"))
        _maxSnoozes = Published(initialValue: d.integer(forKey: "maxSnoozes"))
        _warningSeconds = Published(initialValue: d.integer(forKey: "warningSeconds"))
        _playSounds = Published(initialValue: d.bool(forKey: "playSounds"))
        _naturalBreaks = Published(initialValue: d.bool(forKey: "naturalBreaks"))
        _showCountdown = Published(initialValue: d.bool(forKey: "showCountdown"))
        _pauseForCamera = Published(initialValue: d.bool(forKey: "pauseForCamera"))
        _pauseForMic = Published(initialValue: d.bool(forKey: "pauseForMic"))
        _pauseForVideo = Published(initialValue: d.bool(forKey: "pauseForVideo"))
        _pauseForFullscreen = Published(initialValue: d.bool(forKey: "pauseForFullscreen"))
        _waitForTyping = Published(initialValue: d.bool(forKey: "waitForTyping"))
        _excludedBundleIDs = Published(initialValue: d.stringArray(forKey: "excludedBundleIDs") ?? [])
        _ignoredProcesses = Published(initialValue: d.stringArray(forKey: "ignoredProcesses") ?? [])
        _disabledExercises = Published(initialValue: d.stringArray(forKey: "disabledExercises") ?? [])
        _mochiColor = Published(initialValue: MochiColor(rawValue: d.string(forKey: "mochiColor") ?? "") ?? .pink)
    }

    func resetToRecommended() {
        eyeEnabled = true; eyeInterval = 20; eyeDuration = 20
        stretchEnabled = true; stretchInterval = 60; stretchDuration = 120
        moveEnabled = true; moveInterval = 30; moveDuration = 180
    }

    func isEnabled(_ k: BreakKind) -> Bool {
        switch k {
        case .eye: eyeEnabled
        case .stretch: stretchEnabled
        case .move: moveEnabled
        }
    }

    /// Seconds of screen time between breaks.
    func interval(_ k: BreakKind) -> TimeInterval {
        switch k {
        case .eye: TimeInterval(eyeInterval * 60)
        case .stretch: TimeInterval(stretchInterval * 60)
        case .move: TimeInterval(moveInterval * 60)
        }
    }

    /// Seconds the break lasts.
    func duration(_ k: BreakKind) -> Int {
        switch k {
        case .eye: eyeDuration
        case .stretch: stretchDuration
        case .move: moveDuration
        }
    }

    var enabledExercises: [Exercise] {
        let list = Exercise.catalog.filter { !disabledExercises.contains($0.id) }
        return list.isEmpty ? Exercise.catalog : list
    }
}
