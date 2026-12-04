import SwiftUI

// Custom controls so everything matches the glass look instead of stock
// Form steppers and pop-up menus.

/// A titled group of rows sitting on a glass card.
struct GlassSection<Content: View>: View {
    var title: String? = nil
    var footer: String? = nil
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title {
                Text(title)
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.leading, 6)
            }
            VStack(spacing: 0) { content }
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassCard(cornerRadius: 22)
            if let footer {
                Text(footer)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// System Settings style row: colored icon tile, title, optional subtitle, control on the right.
struct GlassRow<Trailing: View>: View {
    let icon: String
    let tint: Color
    let title: String
    var subtitle: String? = nil
    var showDivider = true
    @ViewBuilder let trailing: Trailing

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(tint.gradient, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                    if let subtitle {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 12)
                trailing
            }
            .padding(.vertical, 9)
            if showDivider {
                Divider().opacity(0.5).padding(.leading, 40)
            }
        }
    }
}

/// − value + in a soft capsule, with the number rolling as it changes.
struct PillStepper: View {
    @Binding var value: Int
    let range: ClosedRange<Int>
    var step = 1
    let format: (Int) -> String

    var body: some View {
        HStack(spacing: 0) {
            button("minus", enabled: value > range.lowerBound) {
                value = max(range.lowerBound, value - step)
            }
            Text(format(value))
                .font(.system(.callout, design: .rounded).weight(.semibold))
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(value)))
                .frame(minWidth: 70)
            button("plus", enabled: value < range.upperBound) {
                value = min(range.upperBound, value + step)
            }
        }
        .padding(3)
        .background(Color.primary.opacity(0.07), in: Capsule())
        .animation(.snappy, value: value)
    }

    private func button(_ symbol: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .bold))
                .frame(width: 26, height: 26)
                .background(Color.primary.opacity(enabled ? 0.08 : 0.03), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(enabled ? Color.primary : Color.secondary.opacity(0.5))
        .disabled(!enabled)
    }
}

/// Segmented choice as a row of capsules. Replaces pop-up menus.
struct ChipPicker<Value: Hashable>: View {
    let options: [(Value, String)]
    @Binding var selection: Value
    @ObservedObject private var settings = Settings.shared

    init(_ options: [(Value, String)], selection: Binding<Value>) {
        self.options = options
        self._selection = selection
    }

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options.indices, id: \.self) { i in
                let selected = options[i].0 == selection
                Button {
                    withAnimation(.snappy) { selection = options[i].0 }
                } label: {
                    Text(options[i].1)
                        .font(.system(.callout, design: .rounded).weight(.medium))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .foregroundStyle(selected ? Color.white : Color.primary)
                        .background {
                            if selected {
                                Capsule().fill(settings.mochiColor.dark.gradient)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(Color.primary.opacity(0.07), in: Capsule())
    }
}

/// Compact tinted slider with a percentage readout.
struct SliderControl: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    @ObservedObject private var settings = Settings.shared

    var body: some View {
        HStack(spacing: 10) {
            Slider(value: $value, in: range)
                .tint(settings.mochiColor.dark)
                .frame(width: 170)
            Text("\(percent)%")
                .font(.system(.callout, design: .rounded).weight(.semibold))
                .monospacedDigit()
                .frame(width: 44, alignment: .trailing)
        }
    }

    private var percent: Int {
        let span = range.upperBound - range.lowerBound
        guard span > 0 else { return 0 }
        return Int(((value - range.lowerBound) / span * 100).rounded())
    }
}

/// Seven round toggles, Monday first. Stores Calendar weekday numbers (1 = Sunday).
struct DayPicker: View {
    @Binding var days: [Int]
    @ObservedObject private var settings = Settings.shared
    private let order = [2, 3, 4, 5, 6, 7, 1]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(order, id: \.self) { day in
                let on = days.contains(day)
                Button {
                    withAnimation(.snappy) {
                        if on { days.removeAll { $0 == day } } else { days.append(day) }
                    }
                } label: {
                    Text(Calendar.current.veryShortWeekdaySymbols[day - 1])
                        .font(.system(.caption, design: .rounded).weight(.semibold))
                        .frame(width: 26, height: 26)
                        .foregroundStyle(on ? Color.white : Color.primary)
                        .background(on ? AnyShapeStyle(settings.mochiColor.dark.gradient) : AnyShapeStyle(Color.primary.opacity(0.07)), in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// Nap buttons (or a wake-up button while napping). Shared by the menu and Settings.
struct NapControls: View {
    @ObservedObject private var scheduler = Scheduler.shared

    var body: some View {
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
                    .help("Nap: turn Mochi off for a while")
                chip("30m", 30)
                chip("1h", 60)
                chip("2h", 120)
                chip("Until I wake it", nil)
            }
        }
    }

    private func chip(_ title: String, _ minutes: Int?) -> some View {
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
        .focusEffectDisabled()
    }
}

/// Version info stamped into Info.plist by build.sh from git.
enum AppInfo {
    private static func value(_ key: String) -> String? {
        Bundle.main.object(forInfoDictionaryKey: key) as? String
    }

    static var version: String { value("CFBundleShortVersionString") ?? "dev" }
    static var build: String { value("CFBundleVersion") ?? "0" }
    static var commit: String? { value("MochiCommit") }

    /// "0.1.2 (34, a1b2c3d)"
    static var full: String {
        var extra = [build]
        if let commit { extra.append(commit) }
        return "\(version) (\(extra.joined(separator: ", ")))"
    }
}

/// Native switch, tinted Mochi's color.
struct MochiSwitch: View {
    @Binding var isOn: Bool
    @ObservedObject private var settings = Settings.shared

    var body: some View {
        Toggle("", isOn: $isOn)
            .labelsHidden()
            .toggleStyle(.switch)
            .tint(settings.mochiColor.dark)
    }
}

/// Soft, slowly drifting color blobs behind translucent windows, so the glass has
/// something to bend.
struct MochiBackdrop: View {
    @ObservedObject private var settings = Settings.shared

    var body: some View {
        ZStack {
            VisualEffectBlur(material: .underWindowBackground, blending: .behindWindow)
            TimelineView(.animation(minimumInterval: 1.0 / 20, paused: false)) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate
                let c = settings.mochiColor
                ZStack {
                    Circle()
                        .fill(c.base.opacity(0.55))
                        .frame(width: 460, height: 460)
                        .offset(x: CGFloat(cos(t * 0.13)) * 160 - 140, y: CGFloat(sin(t * 0.11)) * 110 - 120)
                    Circle()
                        .fill(c.light.opacity(0.6))
                        .frame(width: 380, height: 380)
                        .offset(x: CGFloat(sin(t * 0.09)) * 180 + 220, y: CGFloat(cos(t * 0.12)) * 120 + 140)
                    Circle()
                        .fill(Color(hex: 0x9FD8FF).opacity(0.35))
                        .frame(width: 300, height: 300)
                        .offset(x: CGFloat(cos(t * 0.07 + 2)) * 200 + 60, y: CGFloat(sin(t * 0.1 + 1)) * 160)
                }
                .blur(radius: 90)
            }
        }
        .ignoresSafeArea()
    }
}
