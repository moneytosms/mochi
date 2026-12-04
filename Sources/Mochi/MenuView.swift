import SwiftUI
import AppKit

struct MenuBarLabel: View {
    @ObservedObject private var scheduler = Scheduler.shared
    @ObservedObject private var settings = Settings.shared

    var body: some View {
        HStack(spacing: 3) {
            Image(nsImage: MochiIcon.menuBar(sleeping: scheduler.isResting))
            if settings.showCountdown, let text = scheduler.barText {
                Text(text).monospacedDigit()
            }
        }
    }
}

struct MenuView: View {
    @ObservedObject private var scheduler = Scheduler.shared
    @ObservedObject private var settings = Settings.shared
    @ObservedObject private var stats = Stats.shared

    var body: some View {
        // Ticks only while the popover is open.
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            VStack(alignment: .leading, spacing: 14) {
                header
                timers
                if settings.waterEnabled { WaterRow() }
                WeekChart(days: stats.week)
                actions
                footer
            }
            .padding(16)
            .frame(width: 320)
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            MochiView(mood: scheduler.isResting ? .sleepy : .happy, size: 58)
            VStack(alignment: .leading, spacing: 2) {
                Text("Mochi")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                Text(scheduler.statusText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if stats.streak >= 2 {
                Label("\(stats.streak)", systemImage: "flame.fill")
                    .font(.system(.callout, design: .rounded).weight(.bold))
                    .foregroundStyle(settings.mochiColor.dark)
                    .help("Breaks in a row without skipping")
            }
        }
    }

    @ViewBuilder
    private var timers: some View {
        let kinds = BreakKind.allCases.filter { settings.isEnabled($0) }
        VStack(spacing: 12) {
            if kinds.isEmpty {
                Text("All breaks are turned off in Settings.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            ForEach(kinds) { kind in KindRow(kind: kind) }
        }
        .padding(14)
        .glassCard(cornerRadius: 20)
    }

    @ViewBuilder
    private var actions: some View {
        HStack(spacing: 8) {
            ForEach(BreakKind.allCases) { kind in
                QuickButton(symbol: kind.symbol, title: kind.shortTitle) {
                    closeMenu()
                    scheduler.breakNow(kind)
                }
            }
        }
        if scheduler.isPaused {
            Button {
                withAnimation(.snappy) { scheduler.resume() }
            } label: {
                Label("Wake Mochi up", systemImage: "sun.max.fill")
                    .frame(maxWidth: .infinity)
            }
            .glassButton(prominent: true)
            .controlSize(.large)
        } else {
            HStack(spacing: 6) {
                Image(systemName: "moon.zzz.fill")
                    .foregroundStyle(.secondary)
                    .help("Nap")
                napChip("30m", 30)
                napChip("1h", 60)
                napChip("2h", 120)
                napChip("Until I wake it", nil)
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Button {
                closeMenu()
                SettingsWindowController.shared.show()
            } label: {
                Label("Settings", systemImage: "gearshape.fill")
            }
            .glassButton()
            .keyboardShortcut(",")
            Button {
                withAnimation(.snappy) { scheduler.resetAll() }
            } label: {
                Image(systemName: "arrow.counterclockwise")
            }
            .glassButton()
            .help("Restart all timers")
            Spacer()
            Button {
                NSApp.terminate(nil)
            } label: {
                Image(systemName: "power")
            }
            .glassButton()
            .keyboardShortcut("q")
            .help("Quit Mochi")
        }
    }

    private func napChip(_ title: String, _ minutes: Int?) -> some View {
        Button {
            withAnimation(.snappy) { scheduler.pause(minutes: minutes) }
        } label: {
            Text(title)
                .font(.system(.callout, design: .rounded).weight(.medium))
                .lineLimit(1)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .frame(maxWidth: minutes == nil ? .infinity : nil)
                .background(Color.primary.opacity(0.07), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func closeMenu() {
        NSApp.keyWindow?.close()
    }
}

struct KindRow: View {
    let kind: BreakKind
    private let scheduler = Scheduler.shared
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
            ProgressBar(value: scheduler.progress(kind))
        }
    }
}

struct ProgressBar: View {
    let value: Double
    @ObservedObject private var settings = Settings.shared

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.08))
                Capsule()
                    .fill(LinearGradient(colors: [settings.mochiColor.light, settings.mochiColor.base], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(6, geo.size.width * min(1, max(0, value))))
            }
        }
        .frame(height: 6)
    }
}

/// Glasses of water today, with a +1 button.
struct WaterRow: View {
    @ObservedObject private var stats = Stats.shared
    @ObservedObject private var settings = Settings.shared

    var body: some View {
        let count = stats.today.water
        let goal = max(1, settings.waterGoal)
        HStack(spacing: 12) {
            ZStack {
                Circle().stroke(Color(hex: 0x6CC4FF).opacity(0.2), lineWidth: 4)
                Circle()
                    .trim(from: 0, to: min(1, Double(count) / Double(goal)))
                    .stroke(Color(hex: 0x6CC4FF), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Image(systemName: "drop.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(Color(hex: 0x6CC4FF))
            }
            .frame(width: 30, height: 30)
            VStack(alignment: .leading, spacing: 0) {
                Text("\(count) of \(goal) glasses")
                    .font(.system(.callout, design: .rounded).weight(.semibold))
                    .contentTransition(.numericText(value: Double(count)))
                Text(count >= goal ? "Hydrated. Mochi approves." : "Water today")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if count > 0 {
                Button {
                    withAnimation(.snappy) { stats.addWater(-1) }
                } label: {
                    Image(systemName: "minus")
                }
                .glassButton()
                .help("Oops, one less")
            }
            Button {
                withAnimation(.snappy) { stats.addWater() }
            } label: {
                Image(systemName: "plus")
            }
            .glassButton(prominent: true)
            .help("Drank a glass")
        }
        .controlSize(.small)
        .padding(12)
        .glassCard(cornerRadius: 18)
    }
}

/// Seven tiny bars: breaks taken (filled) and skipped (faint) per day.
struct WeekChart: View {
    let days: [DayStats]
    var height: CGFloat = 44
    @ObservedObject private var settings = Settings.shared

    var body: some View {
        let peak = max(4, days.map { $0.taken + $0.skipped }.max() ?? 0)
        let today = Stats.dayString()
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("This week")
                    .font(.system(.caption, design: .rounded).weight(.semibold))
                Spacer()
                Text("\(days.reduce(0) { $0 + $1.taken }) taken · \(days.reduce(0) { $0 + $1.skipped }) skipped")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(days, id: \.day) { day in
                    VStack(spacing: 4) {
                        VStack(spacing: 2) {
                            Spacer(minLength: 0)
                            if day.skipped > 0 {
                                Capsule()
                                    .fill(Color.primary.opacity(0.15))
                                    .frame(height: height * CGFloat(day.skipped) / CGFloat(peak))
                            }
                            Capsule()
                                .fill(settings.mochiColor.base.gradient)
                                .frame(height: max(3, height * CGFloat(day.taken) / CGFloat(peak)))
                        }
                        .frame(height: height)
                        Text(weekdayLetter(day.day))
                            .font(.system(size: 9, weight: day.day == today ? .bold : .regular, design: .rounded))
                            .foregroundStyle(day.day == today ? Color.primary : Color.secondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(12)
        .glassCard(cornerRadius: 18)
    }

    private func weekdayLetter(_ day: String) -> String {
        guard let date = Stats.date(day) else { return "" }
        return String(Calendar.current.veryShortWeekdaySymbols[Calendar.current.component(.weekday, from: date) - 1])
    }
}

/// Icon-over-label tile for starting a break.
struct QuickButton: View {
    let symbol: String
    let title: String
    let action: () -> Void
    @ObservedObject private var settings = Settings.shared

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(settings.mochiColor.dark)
                Text(title)
                    .font(.system(.caption, design: .rounded).weight(.semibold))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .glassCard(cornerRadius: 16)
            .contentShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }
}
