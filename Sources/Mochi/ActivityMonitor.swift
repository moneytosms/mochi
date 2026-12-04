import AppKit
import AVFoundation
import CoreAudio
import IOKit.pwr_mgt

/// Figures out whether now is a bad moment for a break.
/// Everything here is local, read-only and needs no special permissions.
final class ActivityMonitor {
    static let shared = ActivityMonitor()

    /// Seconds since any keyboard, mouse or trackpad input.
    var idleSeconds: TimeInterval {
        let anyInput = CGEventType(rawValue: ~0)!
        return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
    }

    /// Seconds since the last key press.
    var secondsSinceKeyDown: TimeInterval {
        CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown)
    }

    /// A short human reason if a break should wait, or nil if it's fine to interrupt.
    func busyReason(_ s: Settings) -> String? {
        if let app = NSWorkspace.shared.frontmostApplication,
           let bid = app.bundleIdentifier,
           s.excludedBundleIDs.contains(bid) {
            return "\(app.localizedName ?? "An excluded app") is in front"
        }
        if s.pauseForCamera, isCameraInUse() {
            return "Your camera is on"
        }
        if s.pauseForMic, let who = micUser() {
            return who.isEmpty ? "Your mic is in use" : "\(who) is using the mic"
        }
        if s.pauseForVideo, let who = videoPlayer(ignoring: s.ignoredProcesses) {
            return "\(who) is playing video"
        }
        if s.pauseForFullscreen, let who = fullscreenApp() {
            return "\(who) is full screen"
        }
        return nil
    }

    // MARK: Camera

    /// Created once; its device list stays current as cameras come and go.
    private lazy var cameras = AVCaptureDevice.DiscoverySession(
        deviceTypes: [.builtInWideAngleCamera, .external, .continuityCamera],
        mediaType: .video, position: .unspecified
    )

    func isCameraInUse() -> Bool {
        cameras.devices.contains { $0.isInUseByAnotherApplication }
    }

    // MARK: Microphone

    /// System voice helpers that keep the mic open in the background.
    private let ignoredMicPrefixes = [
        "com.apple.corespeech", "com.apple.assistant", "com.apple.siri",
        "com.apple.SpeechRecognitionCore", "com.apple.dictation",
    ]

    /// Name of the app recording from a mic, "" if unknown, nil if nobody is.
    func micUser() -> String? {
        guard #available(macOS 14.2, *) else { return nil }

        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyProcessObjectList,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let system = AudioObjectID(kAudioObjectSystemObject)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &addr, 0, nil, &size) == 0, size > 0 else { return nil }
        var objects = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(system, &addr, 0, nil, &size, &objects) == 0 else { return nil }

        let me = getpid()
        for obj in objects {
            var runAddr = AudioObjectPropertyAddress(
                mSelector: kAudioProcessPropertyIsRunningInput,
                mScope: kAudioObjectPropertyScopeGlobal,
                mElement: kAudioObjectPropertyElementMain
            )
            var running: UInt32 = 0
            var runSize = UInt32(MemoryLayout<UInt32>.size)
            guard AudioObjectGetPropertyData(obj, &runAddr, 0, nil, &runSize, &running) == 0,
                  running != 0 else { continue }

            var pidAddr = AudioObjectPropertyAddress(
                mSelector: kAudioProcessPropertyPID,
                mScope: kAudioObjectPropertyScopeGlobal,
                mElement: kAudioObjectPropertyElementMain
            )
            var pid: pid_t = 0
            var pidSize = UInt32(MemoryLayout<pid_t>.size)
            _ = AudioObjectGetPropertyData(obj, &pidAddr, 0, nil, &pidSize, &pid)
            if pid == me { continue }

            let bundleID = audioProcessBundleID(obj) ?? ""
            if ignoredMicPrefixes.contains(where: { bundleID.hasPrefix($0) }) { continue }

            return appName(pid: pid, bundleID: bundleID) ?? ""
        }
        return nil
    }

    @available(macOS 14.2, *)
    private func audioProcessBundleID(_ obj: AudioObjectID) -> String? {
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioProcessPropertyBundleID,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var ref: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(obj, &addr, 0, nil, &size, &ref) == 0,
              let value = ref?.takeRetainedValue() else { return nil }
        return value as String
    }

    /// Resolves helper processes (e.g. a browser's audio helper) to the app the user sees.
    private func appName(pid: pid_t, bundleID: String) -> String? {
        if let app = NSRunningApplication(processIdentifier: pid), app.activationPolicy == .regular {
            return app.localizedName
        }
        if !bundleID.isEmpty {
            let owner = NSWorkspace.shared.runningApplications.first { app in
                guard app.activationPolicy == .regular, let bid = app.bundleIdentifier else { return false }
                return bundleID.hasPrefix(bid)
            }
            if let owner { return owner.localizedName }
        }
        return NSRunningApplication(processIdentifier: pid)?.localizedName
    }

    // MARK: Video

    /// Apps playing video (or presenting) hold a "keep the display awake" power assertion.
    func videoPlayer(ignoring ignored: [String]) -> String? {
        var ref: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsByProcess(&ref) == 0,
              let cfDict = ref?.takeRetainedValue() else { return nil }
        let dict = cfDict as NSDictionary

        let me = getpid()
        for (key, value) in dict {
            guard let pidNumber = key as? NSNumber, let list = value as? [[String: Any]] else { continue }
            let pid = pid_t(pidNumber.int32Value)
            if pid == me { continue }

            for assertion in list {
                let type = assertion["AssertType"] as? String ?? ""
                guard type == "PreventUserIdleDisplaySleep" || type == "NoDisplaySleepAssertion" else { continue }

                let processName = assertion["Process Name"] as? String ?? ""
                let assertName = assertion["AssertName"] as? String ?? ""
                let app = NSRunningApplication(processIdentifier: pid)
                var shownName = app?.localizedName ?? (processName.isEmpty ? "Something" : processName)
                if app == nil && (processName.contains("WebKit") || assertName.contains("WebKit")) {
                    shownName = "Safari" // Safari plays media from a WebKit helper process
                }

                let haystack = [processName, assertName, shownName, app?.bundleIdentifier ?? ""]
                let isIgnored = ignored.contains { word in
                    let w = word.trimmingCharacters(in: .whitespaces)
                    return !w.isEmpty && haystack.contains { $0.localizedCaseInsensitiveContains(w) }
                }
                if isIgnored { continue }
                return shownName
            }
        }
        return nil
    }

    // MARK: Full screen

    /// The frontmost app if one of its windows covers a whole display.
    func fullscreenApp() -> String? {
        guard let app = NSWorkspace.shared.frontmostApplication,
              app.bundleIdentifier != Bundle.main.bundleIdentifier else { return nil }
        let pid = app.processIdentifier
        guard let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
                as? [[String: Any]] else { return nil }

        let screens = NSScreen.screens.map { $0.frame.size }
        for window in info {
            guard let owner = window[kCGWindowOwnerPID as String] as? NSNumber, owner.int32Value == pid,
                  let layer = window[kCGWindowLayer as String] as? NSNumber, layer.intValue == 0,
                  let boundsDict = window[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsDict as CFDictionary) else { continue }
            let coversScreen = screens.contains { abs($0.width - bounds.width) < 1 && abs($0.height - bounds.height) < 1 }
            if coversScreen { return app.localizedName ?? "An app" }
        }
        return nil
    }
}
