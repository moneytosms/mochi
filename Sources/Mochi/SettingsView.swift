import SwiftUI
import AppKit
import ServiceManagement
import UniformTypeIdentifiers
import ImageIO

enum SettingsTab: String, CaseIterable, Identifiable {
    case breaks, breakScreen, exercises, smartPause, behavior, about
    var id: String { rawValue }

    var title: String {
        switch self {
        case .breaks: "Breaks"
        case .breakScreen: "Break screen"
        case .exercises: "Exercises"
        case .smartPause: "Smart pause"
        case .behavior: "Behavior"
        case .about: "About"
        }
    }

    var icon: String {
        switch self {
        case .breaks: "timer"
        case .breakScreen: "sparkles"
        case .exercises: "figure.cooldown"
        case .smartPause: "wand.and.stars"
        case .behavior: "slider.horizontal.3"
        case .about: "heart.fill"
        }
    }
}

/// View state for the settings window. Kept in a plain ObservableObject instead of
/// @State, because @State is a macro on newer SDKs and the Command Line Tools
/// don't ship the SwiftUI macro plugin (only full Xcode does).
final class SettingsUIState: ObservableObject {
    static let shared = SettingsUIState()
    @Published var tab: SettingsTab = .breaks
    @Published var status = "Tap Check to see what Mochi sees right now."
    @Published var launchAtLogin = SMAppService.mainApp.status == .enabled
    @Published var loginError: String?

    private var cachedWallpaper: NSImage?

    /// A small thumbnail of the desktop picture for the break screen preview.
    /// Decoded straight to ~1000 px so a 6K wallpaper never sits in memory.
    var wallpaper: NSImage? {
        if let cachedWallpaper { return cachedWallpaper }
        guard let screen = NSScreen.main,
              let url = NSWorkspace.shared.desktopImageURL(for: screen),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: 1000,
            kCGImageSourceCreateThumbnailWithTransform: true,
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let image = NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
        cachedWallpaper = image
        return image
    }

    func releaseCaches() {
        cachedWallpaper = nil
    }
}

/// Owns the Settings window and frees it (and its live previews) when closed.
final class SettingsWindowController: NSObject, NSWindowDelegate {
    static let shared = SettingsWindowController()
    private var window: NSWindow?

    func bringToFrontIfOpen() {
        window?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        // Let AppKit finish closing, then drop the window and everything it holds.
        DispatchQueue.main.async {
            self.window = nil
            SettingsUIState.shared.releaseCaches()
        }
    }

    func show() {
        if window == nil {
            let w = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 840, height: 620),
                styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                backing: .buffered, defer: false
            )
            w.title = "Mochi"
            w.titlebarAppearsTransparent = true
            w.titleVisibility = .hidden
            w.isMovableByWindowBackground = true
            w.isOpaque = false
            w.backgroundColor = .clear
            w.isReleasedWhenClosed = false
            w.minSize = NSSize(width: 720, height: 520)
            w.delegate = self
            w.contentViewController = NSHostingController(rootView: SettingsView())
            w.setContentSize(NSSize(width: 840, height: 620))
            w.center()
            window = w
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}

// MARK: Window

struct SettingsView: View {
    @ObservedObject private var ui = SettingsUIState.shared

    var body: some View {
        ZStack {
            MochiBackdrop()
            HStack(spacing: 0) {
                Sidebar()
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        Text(ui.tab.title)
                            .font(.system(size: 30, weight: .bold, design: .rounded))
                            .padding(.leading, 4)
                        page
                            .id(ui.tab)
                            .transition(.opacity.combined(with: .offset(y: 8)))
                    }
                    .padding(.horizontal, 28)
                    .padding(.top, 34)
                    .padding(.bottom, 28)
                    .frame(maxWidth: 620, alignment: .leading)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.never)
            }
        }
        .frame(minWidth: 720, minHeight: 520)
        .focusEffectDisabled()
        .animation(.snappy, value: ui.tab)
    }

    @ViewBuilder
    private var page: some View {
        switch ui.tab {
        case .breaks: BreaksPage()
        case .breakScreen: BreakScreenPage()
        case .exercises: ExercisesPage()
        case .smartPause: SmartPausePage()
        case .behavior: BehaviorPage()
        case .about: AboutPage()
        }
    }
}

struct Sidebar: View {
    @ObservedObject private var ui = SettingsUIState.shared
    @ObservedObject private var settings = Settings.shared
    @ObservedObject private var scheduler = Scheduler.shared
    @ObservedObject private var stats = Stats.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 10) {
                MochiView(mood: scheduler.isResting ? .sleepy : .happy, size: 40)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Mochi")
                        .font(.system(.title3, design: .rounded).weight(.bold))
                    Text(scheduler.isResting ? "napping" : "on duty")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 6)
            .padding(.top, 34)
            .padding(.bottom, 14)

            ForEach(SettingsTab.allCases) { tab in
                let selected = ui.tab == tab
                Button {
                    ui.tab = tab
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 13, weight: .semibold))
                            .frame(width: 20)
                            .foregroundStyle(selected ? settings.mochiColor.dark : Color.secondary)
                        Text(tab.title)
                            .font(.system(.body, design: .rounded).weight(selected ? .semibold : .regular))
                        Spacer()
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background {
                        if selected {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(settings.mochiColor.base.opacity(0.32))
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .focusEffectDisabled() // no blue keyboard-focus ring on the sidebar
            }

            Spacer()

            VStack(alignment: .leading, spacing: 2) {
                Label(stats.today.taken == 1 ? "1 break today" : "\(stats.today.taken) breaks today", systemImage: "sparkles")
                Text("v\(AppInfo.version)")
                    .foregroundStyle(.tertiary)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(10)
        }
        .padding(10)
        .frame(width: 210)
        .frame(maxHeight: .infinity)
        .glassCard(cornerRadius: 26)
        .padding(10)
    }
}

// MARK: Breaks

struct BreaksPage: View {
    @ObservedObject private var s = Settings.shared
    @ObservedObject private var scheduler = Scheduler.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 16) {
                    MochiView(mood: scheduler.isResting ? .sleepy : .happy, size: 76)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Hi, I'm Mochi!")
                            .font(.system(.title3, design: .rounded).weight(.semibold))
                        Text(scheduler.statusText)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Divider().opacity(0.5)
                NapControls()
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(cornerRadius: 22)

            GlassSection(title: "EYES", footer: "The 20-20-20 rule: every 20 minutes, look at something 20 feet away for 20 seconds.") {
                GlassRow(icon: "eye.fill", tint: Color(hex: 0x5AA9FF), title: "Eye breaks") {
                    MochiSwitch(isOn: $s.eyeEnabled)
                }
                GlassRow(icon: "clock.fill", tint: Color(hex: 0x5AA9FF), title: "Every") {
                    PillStepper(value: $s.eyeInterval, range: 5...120, step: 5) { "\($0) min" }
                }
                GlassRow(icon: "hourglass", tint: Color(hex: 0x5AA9FF), title: "Look away for", showDivider: false) {
                    PillStepper(value: $s.eyeDuration, range: 10...120, step: 5) { formatDuration($0) }
                }
            }
            .opacity(s.eyeEnabled ? 1 : 0.6)

            GlassSection(title: "NECK & POSTURE", footer: "A few gentle seated exercises, about 30 seconds each.") {
                GlassRow(icon: "figure.cooldown", tint: s.mochiColor.dark, title: "Stretch breaks") {
                    MochiSwitch(isOn: $s.stretchEnabled)
                }
                GlassRow(icon: "clock.fill", tint: s.mochiColor.dark, title: "Every") {
                    PillStepper(value: $s.stretchInterval, range: 15...180, step: 5) { "\($0) min" }
                }
                GlassRow(icon: "hourglass", tint: s.mochiColor.dark, title: "Stretch for", showDivider: false) {
                    PillStepper(value: $s.stretchDuration, range: 30...600, step: 30) { formatDuration($0) }
                }
            }
            .opacity(s.stretchEnabled ? 1 : 0.6)

            GlassSection(title: "WATER & WALK", footer: "Research suggests breaking up sitting at least every 30 minutes, even briefly.") {
                GlassRow(icon: "figure.walk", tint: Color(hex: 0x3FBF8A), title: "Move breaks") {
                    MochiSwitch(isOn: $s.moveEnabled)
                }
                GlassRow(icon: "clock.fill", tint: Color(hex: 0x3FBF8A), title: "Every") {
                    PillStepper(value: $s.moveInterval, range: 10...120, step: 5) { "\($0) min" }
                }
                GlassRow(icon: "hourglass", tint: Color(hex: 0x3FBF8A), title: "Up for") {
                    PillStepper(value: $s.moveDuration, range: 60...900, step: 30) { formatDuration($0) }
                }
                GlassRow(icon: "drop.fill", tint: Color(hex: 0x4AB3F4), title: "Water tracker", subtitle: "Tap +1 in the menu or on move breaks", showDivider: s.waterEnabled) {
                    MochiSwitch(isOn: $s.waterEnabled)
                }
                if s.waterEnabled {
                    GlassRow(icon: "target", tint: Color(hex: 0x4AB3F4), title: "Daily goal", showDivider: false) {
                        PillStepper(value: $s.waterGoal, range: 1...20) { "\($0) glasses" }
                    }
                }
            }

            GlassSection(title: "WORK HOURS", footer: "Outside these hours Mochi sleeps and the timers start fresh next time.") {
                GlassRow(icon: "briefcase.fill", tint: Color(hex: 0x7A8699), title: "Only during work hours", showDivider: s.workHoursEnabled) {
                    MochiSwitch(isOn: $s.workHoursEnabled)
                }
                if s.workHoursEnabled {
                    GlassRow(icon: "calendar", tint: Color(hex: 0x7A8699), title: "Days") {
                        DayPicker(days: $s.workDays)
                    }
                    GlassRow(icon: "sunrise.fill", tint: Color(hex: 0xFF9F43), title: "From") {
                        PillStepper(value: $s.workStart, range: 0...1410, step: 30) { formatTimeOfDay($0) }
                    }
                    GlassRow(icon: "sunset.fill", tint: Color(hex: 0xFF6B6B), title: "Until", showDivider: false) {
                        PillStepper(value: $s.workEnd, range: 30...1440, step: 30) { formatTimeOfDay($0) }
                    }
                }
            }

            HStack {
                Button {
                    withAnimation(.snappy) { s.resetToRecommended() }
                } label: {
                    Label("Reset to recommended", systemImage: "arrow.counterclockwise")
                }
                .glassButton()
                Spacer()
                Text("Breaks that land close together merge into one.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: Break screen

struct BreakScreenPage: View {
    @ObservedObject private var s = Settings.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            BreakScreenPreview()

            GlassSection(title: "LOOK") {
                GlassRow(icon: "drop.halffull", tint: Color(hex: 0x5AA9FF), title: "Blur") {
                    SliderControl(value: $s.overlayBlur, range: 0...1)
                }
                GlassRow(icon: "moon.fill", tint: Color(hex: 0x7A8699), title: "Dim") {
                    SliderControl(value: $s.overlayDim, range: 0...0.7)
                }
                GlassRow(icon: "paintbrush.fill", tint: s.mochiColor.dark, title: "Tint with Mochi's color") {
                    MochiSwitch(isOn: $s.overlayTint)
                }
                GlassRow(icon: "bubbles.and.sparkles.fill", tint: Color(hex: 0x8E7CFF), title: "Floating glass bubbles", showDivider: false) {
                    MochiSwitch(isOn: $s.overlayBubbles)
                }
            }

            GlassSection(title: "DURING BREAKS") {
                GlassRow(icon: "wind", tint: Color(hex: 0x5AA9FF), title: "Breathing guide", subtitle: "Mochi breathes with you on eye breaks", showDivider: true) {
                    MochiSwitch(isOn: $s.breathingGuide)
                }
                if s.breathingGuide {
                    GlassRow(icon: "lungs.fill", tint: Color(hex: 0x5AA9FF), title: "Pattern") {
                        ChipPicker(BreathPattern.allCases.map { ($0, $0.name) }, selection: $s.breathPattern)
                    }
                }
                GlassRow(icon: "text.bubble.fill", tint: s.mochiColor.dark, title: "Mochi's little lines", subtitle: "A cute one-liner on each break", showDivider: false) {
                    MochiSwitch(isOn: $s.mochiLines)
                }
            }

            GlassSection(title: "SEE IT FOR REAL", footer: "Previews use your current skip settings, so Esc or Skip gets you out.") {
                HStack(spacing: 10) {
                    ForEach(BreakKind.allCases) { kind in
                        Button {
                            Scheduler.shared.breakNow(kind)
                        } label: {
                            Label(kind.title, systemImage: kind.symbol)
                        }
                        .glassButton()
                    }
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 10)
            }
        }
    }
}

/// Miniature break screen over your wallpaper, updating live as you tweak.
struct BreakScreenPreview: View {
    @ObservedObject private var s = Settings.shared
    private let wallpaper = SettingsUIState.shared.wallpaper

    var body: some View {
        ZStack {
            desktop
                .blur(radius: CGFloat(s.overlayBlur) * 22, opaque: true)
            BreakBackdrop(scale: 0.45)
            VStack(spacing: 6) {
                MochiView(mood: .lookingAway, size: 70)
                Text("Look far away")
                    .font(.system(.headline, design: .rounded))
                Text("0:20")
                    .font(.system(.caption, design: .rounded).monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 26)
            .padding(.vertical, 16)
            .glassCard(cornerRadius: 22)
        }
        .frame(height: 280)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Color.white.opacity(0.15), lineWidth: 1))
        .shadow(color: .black.opacity(0.2), radius: 16, y: 8)
        .animation(.snappy, value: s.overlayBlur)
        .animation(.snappy, value: s.overlayDim)
    }

    /// Your wallpaper plus a couple of fake windows, so the blur has detail to soften.
    private var desktop: some View {
        ZStack {
            if let wallpaper {
                Image(nsImage: wallpaper)
                    .resizable()
                    .scaledToFill()
            } else {
                LinearGradient(colors: [Color(hex: 0x6A8CAF), Color(hex: 0xE7B7C8)], startPoint: .topLeading, endPoint: .bottomTrailing)
            }
            HStack(alignment: .top, spacing: 18) {
                fakeWindow(lines: 7).frame(width: 190, height: 150)
                fakeWindow(lines: 4).frame(width: 150, height: 110).offset(y: 50)
            }
        }
    }

    private func fakeWindow(lines: Int) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 4) {
                Circle().fill(Color(hex: 0xFF5F57)).frame(width: 7, height: 7)
                Circle().fill(Color(hex: 0xFEBC2E)).frame(width: 7, height: 7)
                Circle().fill(Color(hex: 0x28C840)).frame(width: 7, height: 7)
            }
            ForEach(0..<lines, id: \.self) { i in
                Capsule()
                    .fill(Color.black.opacity(0.18))
                    .frame(width: CGFloat(40 + (i * 37) % 110), height: 6)
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.white.opacity(0.85), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

// MARK: Exercises

struct ExercisesPage: View {
    @ObservedObject private var s = Settings.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Mochi rotates through these during stretch breaks. Tap to turn one off.")
                .foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: 14)], spacing: 14) {
                ForEach(Exercise.catalog) { exercise in
                    ExerciseTile(exercise: exercise, isOn: !s.disabledExercises.contains(exercise.id)) {
                        toggle(exercise.id)
                    }
                }
            }
            Text("Move slowly and stay within a comfortable range. Skip anything that hurts.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func toggle(_ id: String) {
        withAnimation(.snappy) {
            if s.disabledExercises.contains(id) {
                s.disabledExercises.removeAll { $0 == id }
            } else {
                s.disabledExercises.append(id)
            }
        }
    }
}

struct ExerciseTile: View {
    let exercise: Exercise
    let isOn: Bool
    let action: () -> Void
    @ObservedObject private var settings = Settings.shared

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                ExerciseFigure(exercise: exercise, animated: isOn)
                    .frame(height: 110)
                Text(exercise.name)
                    .font(.system(.callout, design: .rounded).weight(.semibold))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                Text(exercise.focus.uppercased())
                    .font(.caption2.weight(.bold))
                    .tracking(1.1)
                    .foregroundStyle(settings.mochiColor.dark)
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .overlay(alignment: .topTrailing) {
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 18))
                    .foregroundStyle(isOn ? settings.mochiColor.dark : Color.secondary)
                    .padding(10)
            }
            .glassCard(cornerRadius: 22)
            .opacity(isOn ? 1 : 0.5)
            .saturation(isOn ? 1 : 0)
            .contentShape(RoundedRectangle(cornerRadius: 22))
        }
        .buttonStyle(.plain)
    }
}

// MARK: Smart pause

struct SmartPausePage: View {
    @ObservedObject private var s = Settings.shared
    @ObservedObject private var ui = SettingsUIState.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            GlassSection(title: "HOLD BREAKS WHILE", footer: "Mochi waits and shows the break as soon as you're free. Everything is checked on your Mac and nothing leaves it.") {
                GlassRow(icon: "video.fill", tint: Color(hex: 0xFF6B6B), title: "Your camera is on", subtitle: "Calls and recordings") {
                    MochiSwitch(isOn: $s.pauseForCamera)
                }
                GlassRow(icon: "mic.fill", tint: Color(hex: 0xFF9F43), title: "The mic is in use", subtitle: "Meetings, voice notes, dictation") {
                    MochiSwitch(isOn: $s.pauseForMic)
                }
                GlassRow(icon: "play.rectangle.fill", tint: Color(hex: 0x8E7CFF), title: "A video is playing", subtitle: "Also slideshows that are presenting") {
                    MochiSwitch(isOn: $s.pauseForVideo)
                }
                GlassRow(icon: "arrow.up.left.and.arrow.down.right", tint: Color(hex: 0x5AA9FF), title: "An app is full screen") {
                    MochiSwitch(isOn: $s.pauseForFullscreen)
                }
                GlassRow(icon: "keyboard.fill", tint: Color(hex: 0x3FBF8A), title: "You're mid-sentence", subtitle: "Waits up to 15 s for a pause in typing", showDivider: false) {
                    MochiSwitch(isOn: $s.waitForTyping)
                }
            }

            GlassSection(title: "NEVER INTERRUPT THESE APPS") {
                ForEach(s.excludedBundleIDs, id: \.self) { bundleID in
                    HStack {
                        AppRow(bundleID: bundleID)
                        Spacer()
                        Button {
                            withAnimation(.snappy) { s.excludedBundleIDs.removeAll { $0 == bundleID } }
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 10, weight: .bold))
                                .frame(width: 22, height: 22)
                                .background(Color.primary.opacity(0.08), in: Circle())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 7)
                    Divider().opacity(0.5)
                }
                HStack {
                    Button(action: addApp) {
                        Label("Add app", systemImage: "plus")
                    }
                    .glassButton()
                    Spacer()
                }
                .padding(.vertical, 8)
            }

            GlassSection(title: "DON'T COUNT AS VIDEO", footer: "Tools like caffeinate keep the screen awake without playing anything. Comma separated.") {
                TextField("caffeinate, Amphetamine", text: Binding(
                    get: { s.ignoredProcesses.joined(separator: ", ") },
                    set: { s.ignoredProcesses = $0.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty } }
                ))
                .textFieldStyle(.plain)
                .padding(.vertical, 10)
            }

            GlassSection(title: "RIGHT NOW") {
                HStack(spacing: 12) {
                    Text(ui.status)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button {
                        withAnimation(.snappy) {
                            ui.status = ActivityMonitor.shared.busyReason(s) ?? "All clear. A break would show right now."
                        }
                    } label: {
                        Label("Check", systemImage: "magnifyingglass")
                    }
                    .glassButton(prominent: true)
                }
                .padding(.vertical, 10)
            }
        }
    }

    private func addApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowsMultipleSelection = true
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            if let id = Bundle(url: url)?.bundleIdentifier, !s.excludedBundleIDs.contains(id) {
                s.excludedBundleIDs.append(id)
            }
        }
    }
}

struct AppRow: View {
    let bundleID: String

    var body: some View {
        let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
        HStack(spacing: 10) {
            if let url {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                    .resizable()
                    .frame(width: 24, height: 24)
                Text(FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: ""))
            } else {
                Image(systemName: "app.dashed")
                    .frame(width: 24, height: 24)
                Text(bundleID)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: Behavior

struct BehaviorPage: View {
    @ObservedObject private var s = Settings.shared
    @ObservedObject private var ui = SettingsUIState.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            GlassSection(title: "SKIPPING", footer: s.skipMode == .strict ? "Emergency exit: press Esc five times quickly." : nil) {
                GlassRow(icon: "forward.fill", tint: Color(hex: 0xFF6B9A), title: "Skip button") {
                    ChipPicker([(SkipMode.gentle, "Anytime"), (SkipMode.delayed, "After a bit"), (SkipMode.strict, "Never")], selection: $s.skipMode)
                }
                if s.skipMode == .delayed {
                    GlassRow(icon: "timer", tint: Color(hex: 0xFF6B9A), title: "Shows up after") {
                        PillStepper(value: $s.skipDelay, range: 1...60) { "\($0) s" }
                    }
                }
                GlassRow(icon: "moon.zzz.fill", tint: Color(hex: 0x8E7CFF), title: "Snooze length") {
                    PillStepper(value: $s.snoozeMinutes, range: 1...30) { "\($0) min" }
                }
                GlassRow(icon: "repeat", tint: Color(hex: 0x8E7CFF), title: "Snoozes in a row", showDivider: false) {
                    PillStepper(value: $s.maxSnoozes, range: 0...5) { $0 == 0 ? "Off" : "\($0)" }
                }
            }

            GlassSection(title: "HEADS-UP") {
                GlassRow(icon: "bell.fill", tint: Color(hex: 0xFF9F43), title: "Warn me before a break") {
                    PillStepper(value: $s.warningSeconds, range: 0...60, step: 5) { $0 == 0 ? "Off" : "\($0) s" }
                }
                GlassRow(icon: "figure.walk.departure", tint: Color(hex: 0x3FBF8A), title: "Time away counts as a break", subtitle: "Locking, sleeping or 2+ min idle") {
                    MochiSwitch(isOn: $s.naturalBreaks)
                }
                GlassRow(icon: "speaker.wave.2.fill", tint: Color(hex: 0x5AA9FF), title: "Sounds", showDivider: false) {
                    MochiSwitch(isOn: $s.playSounds)
                }
            }

            GlassSection(title: "LOOK & FEEL", footer: ui.loginError) {
                GlassRow(icon: "paintpalette.fill", tint: s.mochiColor.dark, title: "Mochi's color") {
                    HStack(spacing: 12) {
                        ForEach(MochiColor.allCases) { color in
                            Button {
                                withAnimation(.snappy) { s.mochiColor = color }
                            } label: {
                                Circle()
                                    .fill(LinearGradient(colors: [color.light, color.base], startPoint: .top, endPoint: .bottom))
                                    .frame(width: 22, height: 22)
                                    .overlay(Circle().strokeBorder(color.dark.opacity(0.5), lineWidth: 1))
                                    .padding(3)
                                    .overlay(Circle().strokeBorder(Color.primary.opacity(s.mochiColor == color ? 0.7 : 0), lineWidth: 2))
                            }
                            .buttonStyle(.plain)
                            .help(color.name)
                        }
                    }
                }
                GlassRow(icon: "menubar.rectangle", tint: Color(hex: 0x7A8699), title: "Countdown in the menu bar") {
                    MochiSwitch(isOn: $s.showCountdown)
                }
                GlassRow(icon: "dock.rectangle", tint: Color(hex: 0x7A8699), title: "Show in the Dock", subtitle: "Off makes Mochi menu-bar only") {
                    MochiSwitch(isOn: $s.showInDock)
                }
                GlassRow(icon: "power", tint: Color(hex: 0x7A8699), title: "Open at login", showDivider: false) {
                    MochiSwitch(isOn: $ui.launchAtLogin)
                        .onChange(of: ui.launchAtLogin) { _, enabled in
                            do {
                                if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                                ui.loginError = nil
                            } catch {
                                ui.loginError = "Couldn't change login items. Make sure Mochi is in /Applications."
                            }
                        }
                }
            }
        }
    }
}

// MARK: About

struct AboutPage: View {
    @ObservedObject private var stats = Stats.shared
    @ObservedObject private var settings = Settings.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            VStack(spacing: 12) {
                MochiView(mood: .cheering, size: 150)
                Text("A tiny break buddy for your eyes, neck and legs.")
                    .font(.system(.title3, design: .rounded))
                    .foregroundStyle(.secondary)
                HStack(spacing: 10) {
                    statPill("\(stats.today.taken)", "today", "checkmark.circle.fill")
                    statPill("\(stats.streak)", "in a row", "flame.fill")
                    if settings.waterEnabled {
                        statPill("\(stats.today.water)/\(settings.waterGoal)", "water", "drop.fill")
                    }
                }
            }
            .padding(26)
            .frame(maxWidth: .infinity)
            .glassCard(cornerRadius: 28)

            WeekChart(days: stats.week, height: 80)

            HStack(spacing: 12) {
                Link(destination: URL(string: "https://github.com/moneytosms/mochi")!) {
                    Label("GitHub", systemImage: "chevron.left.forwardslash.chevron.right")
                }
                .glassButton()
                Link(destination: URL(string: "https://github.com/moneytosms/mochi/releases")!) {
                    Label("Releases", systemImage: "arrow.down.circle")
                }
                .glassButton()
                Spacer()
                Text("Version \(AppInfo.full) · MIT")
                    .textSelection(.enabled)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func statPill(_ value: String, _ label: String, _ symbol: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
                .foregroundStyle(settings.mochiColor.dark)
            Text(value)
                .font(.system(.callout, design: .rounded).weight(.bold))
                .monospacedDigit()
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(settings.mochiColor.base.opacity(0.22), in: Capsule())
    }
}
