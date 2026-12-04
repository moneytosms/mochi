import SwiftUI
import AppKit
import ServiceManagement
import UniformTypeIdentifiers

final class SettingsWindowController {
    static let shared = SettingsWindowController()
    private var window: NSWindow?

    func show() {
        if window == nil {
            let host = NSHostingController(rootView: SettingsView())
            let w = NSWindow(contentViewController: host)
            w.title = "Mochi"
            w.styleMask = [.titled, .closable, .miniaturizable]
            w.isReleasedWhenClosed = false
            w.setContentSize(NSSize(width: 580, height: 620))
            w.center()
            window = w
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}

struct SettingsView: View {
    var body: some View {
        TabView {
            BreaksPane().tabItem { Label("Breaks", systemImage: "timer") }
            ExercisesPane().tabItem { Label("Exercises", systemImage: "figure.cooldown") }
            SmartPausePane().tabItem { Label("Smart pause", systemImage: "wand.and.stars") }
            BehaviorPane().tabItem { Label("Behavior", systemImage: "slider.horizontal.3") }
            AboutPane().tabItem { Label("About", systemImage: "heart") }
        }
        .frame(width: 580, height: 620)
    }
}

// MARK: Breaks

struct BreaksPane: View {
    @ObservedObject private var s = Settings.shared

    var body: some View {
        Form {
            Section {
                HStack(spacing: 14) {
                    MochiView(mood: .happy, size: 64)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Hi, I'm Mochi!")
                            .font(.system(.title3, design: .rounded).weight(.semibold))
                        Text("I live in your menu bar and nudge you to rest your eyes, stretch and move. The defaults follow common guidelines, but everything here is yours to tweak.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.vertical, 4)
            }

            Section {
                Toggle("Eye breaks", isOn: $s.eyeEnabled)
                Stepper("Every \(s.eyeInterval) min", value: $s.eyeInterval, in: 5...120, step: 5)
                    .disabled(!s.eyeEnabled)
                Stepper("Look away for \(formatDuration(s.eyeDuration))", value: $s.eyeDuration, in: 10...120, step: 5)
                    .disabled(!s.eyeEnabled)
            } header: {
                Text("Eyes")
            } footer: {
                Text("The 20-20-20 rule: every 20 minutes, look at something 20 feet away for 20 seconds.")
            }

            Section {
                Toggle("Stretch breaks", isOn: $s.stretchEnabled)
                Stepper("Every \(s.stretchInterval) min", value: $s.stretchInterval, in: 15...180, step: 5)
                    .disabled(!s.stretchEnabled)
                Stepper("Stretch for \(formatDuration(s.stretchDuration))", value: $s.stretchDuration, in: 30...600, step: 30)
                    .disabled(!s.stretchEnabled)
            } header: {
                Text("Neck & posture")
            } footer: {
                Text("A few gentle seated exercises, about 30 seconds each.")
            }

            Section {
                Toggle("Move breaks", isOn: $s.moveEnabled)
                Stepper("Every \(s.moveInterval) min", value: $s.moveInterval, in: 10...120, step: 5)
                    .disabled(!s.moveEnabled)
                Stepper("Up for \(formatDuration(s.moveDuration))", value: $s.moveDuration, in: 60...900, step: 30)
                    .disabled(!s.moveEnabled)
            } header: {
                Text("Water & walk")
            } footer: {
                Text("Research suggests breaking up sitting at least every 30 minutes, even for a few minutes.")
            }

            Section {
                HStack {
                    Button("Reset to recommended") { s.resetToRecommended() }
                    Spacer()
                    Text("Breaks that land close together merge into one.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: Exercises

struct ExercisesPane: View {
    @ObservedObject private var s = Settings.shared

    var body: some View {
        Form {
            Section {
                ForEach(Exercise.catalog) { exercise in
                    HStack(spacing: 12) {
                        ExerciseFigure(exercise: exercise)
                            .frame(width: 46, height: 55)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(exercise.name)
                            Text("\(exercise.focus) · \(exercise.cue)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Toggle("", isOn: binding(for: exercise.id))
                            .labelsHidden()
                    }
                }
            } header: {
                Text("Mochi rotates through these during stretch breaks")
            } footer: {
                Text("Move slowly and stay within a comfortable range. Skip anything that hurts.")
            }
        }
        .formStyle(.grouped)
    }

    private func binding(for id: String) -> Binding<Bool> {
        Binding(
            get: { !s.disabledExercises.contains(id) },
            set: { on in
                if on {
                    s.disabledExercises.removeAll { $0 == id }
                } else if !s.disabledExercises.contains(id) {
                    s.disabledExercises.append(id)
                }
            }
        )
    }
}

// MARK: Smart pause

struct SmartPausePane: View {
    @ObservedObject private var s = Settings.shared
    @State private var status = "Tap Check to see what Mochi sees right now."

    var body: some View {
        Form {
            Section {
                Toggle("Camera is on (calls, recordings)", isOn: $s.pauseForCamera)
                Toggle("Microphone is in use", isOn: $s.pauseForMic)
                Toggle("Video is playing or a slideshow is presenting", isOn: $s.pauseForVideo)
                Toggle("An app is full screen", isOn: $s.pauseForFullscreen)
                Toggle("Let me finish typing first", isOn: $s.waitForTyping)
            } header: {
                Text("Hold breaks while…")
            } footer: {
                Text("Mochi waits and shows the break as soon as you're free. Everything is checked locally and nothing leaves your Mac.")
            }

            Section {
                ForEach(s.excludedBundleIDs, id: \.self) { bundleID in
                    HStack {
                        AppRow(bundleID: bundleID)
                        Spacer()
                        Button {
                            s.excludedBundleIDs.removeAll { $0 == bundleID }
                        } label: {
                            Image(systemName: "minus.circle.fill").foregroundStyle(.secondary)
                        }
                        .buttonStyle(.borderless)
                    }
                }
                Button("Add app…", action: addApp)
            } header: {
                Text("Never interrupt while these apps are in front")
            }

            Section {
                TextField("Process names", text: Binding(
                    get: { s.ignoredProcesses.joined(separator: ", ") },
                    set: { s.ignoredProcesses = $0.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty } }
                ))
            } header: {
                Text("Don't treat these as video")
            } footer: {
                Text("Tools like caffeinate keep the screen awake without playing anything. Comma separated.")
            }

            Section {
                HStack {
                    Text(status)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button("Check") {
                        status = ActivityMonitor.shared.busyReason(s) ?? "All clear. A break would show right now."
                    }
                }
            } header: {
                Text("Right now")
            }
        }
        .formStyle(.grouped)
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
        HStack(spacing: 8) {
            if let url {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                    .resizable()
                    .frame(width: 20, height: 20)
                Text(FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: ""))
            } else {
                Image(systemName: "app.dashed")
                    .frame(width: 20, height: 20)
                Text(bundleID)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: Behavior

struct BehaviorPane: View {
    @ObservedObject private var s = Settings.shared
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?

    var body: some View {
        Form {
            Section("Skipping") {
                Picker("Skip button", selection: $s.skipMode) {
                    ForEach(SkipMode.allCases) { mode in
                        Text(mode.label).tag(mode)
                    }
                }
                if s.skipMode == .delayed {
                    Stepper("Shows up after \(s.skipDelay) s", value: $s.skipDelay, in: 1...60)
                }
                if s.skipMode == .strict {
                    Text("Emergency exit: press Esc five times quickly.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Stepper("Snooze for \(s.snoozeMinutes) min", value: $s.snoozeMinutes, in: 1...30)
                Stepper(s.maxSnoozes == 0 ? "No snoozing" : "Up to \(s.maxSnoozes) snoozes in a row",
                        value: $s.maxSnoozes, in: 0...5)
            }

            Section("Heads-up") {
                Stepper(s.warningSeconds == 0 ? "No heads-up" : "Heads-up \(s.warningSeconds) s before a break",
                        value: $s.warningSeconds, in: 0...60, step: 5)
                Toggle("Count time away from the Mac as a break", isOn: $s.naturalBreaks)
                Toggle("Sounds", isOn: $s.playSounds)
            }

            Section("Look") {
                Picker("Mochi's color", selection: $s.mochiColor) {
                    ForEach(MochiColor.allCases) { color in
                        Text(color.name).tag(color)
                    }
                }
                Toggle("Show countdown in the menu bar", isOn: $s.showCountdown)
                Toggle("Open Mochi at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, enabled in
                        do {
                            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                            loginError = nil
                        } catch {
                            loginError = "Couldn't change this. Make sure Mochi is in /Applications."
                        }
                    }
                if let loginError {
                    Text(loginError).font(.caption).foregroundStyle(.red)
                }
            }

            Section("Try it") {
                HStack {
                    ForEach(BreakKind.allCases) { kind in
                        Button(kind.title) { Scheduler.shared.breakNow(kind) }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: About

struct AboutPane: View {
    @ObservedObject private var scheduler = Scheduler.shared

    var body: some View {
        VStack(spacing: 14) {
            Spacer()
            MochiView(mood: .cheering, size: 150)
            Text("Mochi")
                .font(.system(size: 30, weight: .bold, design: .rounded))
            Text("A tiny break buddy for your eyes, neck and legs.")
                .foregroundStyle(.secondary)
            Text(scheduler.breaksToday == 1 ? "1 break taken today" : "\(scheduler.breaksToday) breaks taken today")
                .font(.callout)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(Settings.shared.mochiColor.base.opacity(0.25), in: Capsule())
            Spacer()
            HStack(spacing: 16) {
                Link("GitHub", destination: URL(string: "https://github.com/moneytosms/mochi")!)
                Text("Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev")")
                    .foregroundStyle(.secondary)
                Text("MIT License").foregroundStyle(.secondary)
            }
            .font(.caption)
            .padding(.bottom, 16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
