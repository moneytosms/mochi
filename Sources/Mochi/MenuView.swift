import SwiftUI
import AppKit

struct MenuBarLabel: View {
    @ObservedObject private var scheduler = Scheduler.shared
    @ObservedObject private var settings = Settings.shared

    var body: some View {
        HStack(spacing: 3) {
            Image(nsImage: MochiIcon.menuBar(sleeping: scheduler.isPaused))
            if settings.showCountdown, let text = scheduler.menuBarText {
                Text(text).monospacedDigit()
            }
        }
    }
}

struct MenuView: View {
    @ObservedObject private var scheduler = Scheduler.shared
    @ObservedObject private var settings = Settings.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                MochiView(mood: scheduler.isPaused ? .sleepy : .happy, size: 54)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Mochi")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                    Text(scheduler.statusText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if scheduler.breaksToday > 0 {
                    Text("\(scheduler.breaksToday)")
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(settings.mochiColor.base.opacity(0.35), in: Capsule())
                        .help("Breaks taken today")
                }
            }

            VStack(spacing: 12) {
                ForEach(BreakKind.allCases) { kind in
                    if settings.isEnabled(kind) { KindRow(kind: kind) }
                }
                if !BreakKind.allCases.contains(where: { settings.isEnabled($0) }) {
                    Text("All breaks are turned off in Settings.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(12)
            .glassCard(cornerRadius: 18)

            HStack(spacing: 8) {
                Menu {
                    ForEach(BreakKind.allCases) { kind in
                        Button(kind.title) {
                            closeMenu()
                            scheduler.breakNow(kind)
                        }
                    }
                } label: {
                    Label("Break now", systemImage: "play.fill")
                }
                .fixedSize()

                if scheduler.isPaused {
                    Button {
                        scheduler.resume()
                    } label: {
                        Label("Wake Mochi", systemImage: "sun.max.fill")
                    }
                } else {
                    Menu {
                        Button("For 30 minutes") { scheduler.pause(minutes: 30) }
                        Button("For 1 hour") { scheduler.pause(minutes: 60) }
                        Button("For 2 hours") { scheduler.pause(minutes: 120) }
                        Divider()
                        Button("Until I wake it") { scheduler.pause(minutes: nil) }
                    } label: {
                        Label("Nap", systemImage: "moon.zzz.fill")
                    }
                    .fixedSize()
                }
                Spacer(minLength: 0)
                Button {
                    scheduler.resetAll()
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                }
                .help("Restart all timers")
            }

            Divider()

            HStack {
                Button("Settings…") {
                    closeMenu()
                    SettingsWindowController.shared.show()
                }
                .keyboardShortcut(",")
                Spacer()
                Button("Quit Mochi") { NSApp.terminate(nil) }
                    .keyboardShortcut("q")
            }
            .buttonStyle(.borderless)
        }
        .padding(16)
        .frame(width: 310)
    }

    private func closeMenu() {
        NSApp.keyWindow?.close()
    }
}

struct KindRow: View {
    let kind: BreakKind
    @ObservedObject private var scheduler = Scheduler.shared
    @ObservedObject private var settings = Settings.shared

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                Image(systemName: kind.symbol)
                    .frame(width: 18)
                    .foregroundStyle(settings.mochiColor.dark)
                Text(kind.title)
                    .font(.callout)
                Spacer()
                Text(formatClock(scheduler.remaining(kind)))
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.08))
                    Capsule()
                        .fill(LinearGradient(colors: [settings.mochiColor.light, settings.mochiColor.base], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(6, geo.size.width * scheduler.progress(kind)))
                }
            }
            .frame(height: 6)
        }
    }
}
