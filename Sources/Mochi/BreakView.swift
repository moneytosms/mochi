import SwiftUI

struct BreakView: View {
    @ObservedObject var session: BreakSession
    let isPrimary: Bool
    @ObservedObject private var settings = Settings.shared

    var body: some View {
        ZStack {
            BreakBackdrop()
            if isPrimary { card } else { secondary }
        }
    }

    // MARK: Main display

    private var card: some View {
        VStack(spacing: 22) {
            header
            if let line = session.line { MochiSays(text: line) }
            content
                .id(session.index)
                .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
            if session.segments.count > 1 { progressDots }
            controls
        }
        .padding(32)
        .frame(width: 580)
        .glassCard(cornerRadius: 36)
        .animation(.spring(response: 0.5, dampingFraction: 0.85), value: session.index)
        .animation(.easeInOut(duration: 0.3), value: session.canSkip)
    }

    private var header: some View {
        HStack {
            Label(session.plan.title, systemImage: session.plan.primary.symbol)
                .font(.system(.headline, design: .rounded))
            Spacer()
            Text(formatClock(TimeInterval(session.totalLeft)))
                .font(.system(.headline, design: .rounded).monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch session.current {
        case .eye(let seconds):
            EyeContent(left: session.segmentLeft, total: seconds)
        case .exercise(let exercise, let seconds):
            ExerciseContent(exercise: exercise, left: session.segmentLeft, total: seconds)
        case .move(let seconds):
            MoveContent(left: session.segmentLeft, total: seconds)
        }
    }

    private var progressDots: some View {
        HStack(spacing: 6) {
            ForEach(0..<session.segments.count, id: \.self) { i in
                Capsule()
                    .fill(i <= session.index ? settings.mochiColor.base : Color.primary.opacity(0.15))
                    .frame(width: i == session.index ? 22 : 8, height: 8)
            }
        }
    }

    private var controls: some View {
        HStack(spacing: 12) {
            if session.canSnooze {
                Button {
                    session.end(.snoozed)
                } label: {
                    Label("Snooze \(session.snoozeMinutes) min", systemImage: "moon.zzz.fill")
                }
                .glassButton()
            }
            if session.canSkip {
                Button {
                    session.end(.skipped)
                } label: {
                    Label("Skip", systemImage: "forward.fill")
                }
                .glassButton()
                .transition(.opacity)
            } else if session.skipMode == .delayed {
                Text("Skip in \(max(0, session.skipDelay - session.elapsed))s")
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .controlSize(.large)
        .overlay(alignment: .bottom) {
            if session.skipMode == .strict {
                Text("Emergency? Press Esc five times.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .offset(y: 26)
            }
        }
    }

    // MARK: Other displays

    private var secondary: some View {
        VStack(spacing: 10) {
            MochiView(mood: .lookingAway, size: 110)
            Text(formatClock(TimeInterval(session.totalLeft)))
                .font(.system(.title2, design: .rounded).monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .padding(28)
        .glassCard(cornerRadius: 30)
    }
}

/// Dim, tint and floating glass bubbles behind the break card. Shared with the
/// preview in Settings so what you tweak is what you get.
struct BreakBackdrop: View {
    var scale: CGFloat = 1
    @ObservedObject private var settings = Settings.shared

    var body: some View {
        ZStack {
            Color.black.opacity(settings.overlayDim)
            if settings.overlayTint {
                RadialGradient(colors: [settings.mochiColor.base.opacity(0.35), settings.mochiColor.light.opacity(0.08), .clear],
                               center: .center, startRadius: 0, endRadius: 700 * scale)
            }
            if settings.overlayBubbles {
                BubbleField(scale: scale)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

/// A handful of glass bubbles drifting slowly upward.
struct BubbleField: View {
    var scale: CGFloat = 1
    @ObservedObject private var settings = Settings.shared

    private let seeds: [(x: Double, size: Double, speed: Double, phase: Double)] = [
        (0.08, 70, 0.020, 0.0), (0.22, 36, 0.032, 0.35), (0.37, 54, 0.024, 0.7),
        (0.63, 42, 0.028, 0.15), (0.78, 82, 0.018, 0.55), (0.9, 30, 0.035, 0.85),
        (0.5, 24, 0.04, 0.45),
    ]

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: false)) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate
                ZStack {
                    ForEach(seeds.indices, id: \.self) { i in
                        let seed = seeds[i]
                        let size = CGFloat(seed.size) * scale
                        let progress = (t * seed.speed + seed.phase).truncatingRemainder(dividingBy: 1)
                        let y = geo.size.height * (1.1 - 1.25 * CGFloat(progress))
                        let x = geo.size.width * CGFloat(seed.x) + CGFloat(sin(t * 0.6 + Double(i))) * 24 * scale
                        Circle()
                            .fill(settings.mochiColor.light.opacity(0.18))
                            .frame(width: size, height: size)
                            .glassCard(cornerRadius: size / 2)
                            .overlay(
                                Circle()
                                    .fill(Color.white.opacity(0.5))
                                    .frame(width: size * 0.22, height: size * 0.22)
                                    .offset(x: -size * 0.2, y: -size * 0.2)
                            )
                            .position(x: x, y: y)
                    }
                }
            }
        }
    }
}

// MARK: Segment content

struct EyeContent: View {
    let left: Int
    let total: Int
    @ObservedObject private var settings = Settings.shared

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !settings.breathingGuide)) { timeline in
            let breath: (label: String, scale: Double)? = settings.breathingGuide
                ? Breathing.phase(settings.breathPattern, at: timeline.date.timeIntervalSinceReferenceDate)
                : nil
            VStack(spacing: 16) {
                ZStack {
                    CountdownRing(progress: 1 - Double(left) / Double(max(total, 1)))
                        .frame(width: 230, height: 230)
                    MochiView(mood: .lookingAway, size: 150)
                        .scaleEffect(CGFloat(0.88 + 0.2 * (breath?.scale ?? 0.6)))
                }
                Text("Look far away")
                    .font(.system(size: 30, weight: .semibold, design: .rounded))
                if let breath {
                    Text(breath.label)
                        .font(.system(.title3, design: .rounded).weight(.medium))
                        .foregroundStyle(settings.mochiColor.dark)
                        .contentTransition(.opacity)
                        .animation(.easeInOut(duration: 0.4), value: breath.label)
                }
                Text("Find something at least 20 feet (6 m) away and let your eyes go soft. Blink slowly.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: 420)
                Text("\(left)s")
                    .font(.system(.title2, design: .rounded).monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// Where in a breathing pattern we are: the cue to show and how inflated Mochi is (0...1).
enum Breathing {
    static func phase(_ pattern: BreathPattern, at time: Double) -> (label: String, scale: Double) {
        let phases = pattern.phases
        let cycle = phases.reduce(0) { $0 + $1.seconds }
        guard cycle > 0 else { return ("", 0) }
        var t = time.truncatingRemainder(dividingBy: cycle)
        var from = phases.last?.scale ?? 0
        for phase in phases {
            if t < phase.seconds {
                let x = t / phase.seconds
                let eased = x * x * (3 - 2 * x)
                return (phase.label, from + (phase.scale - from) * eased)
            }
            t -= phase.seconds
            from = phase.scale
        }
        return (phases.first?.label ?? "", 0)
    }
}

/// Mochi's little speech bubble.
struct MochiSays: View {
    let text: String

    var body: some View {
        HStack(spacing: 10) {
            MochiView(mood: .happy, size: 30)
            Text(text)
                .font(.system(.callout, design: .rounded))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

struct ExerciseContent: View {
    let exercise: Exercise
    let left: Int
    let total: Int
    @ObservedObject private var settings = Settings.shared

    var body: some View {
        HStack(alignment: .center, spacing: 28) {
            ZStack {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(Color.primary.opacity(0.05))
                ExerciseFigure(exercise: exercise)
                    .padding(14)
            }
            .frame(width: 220, height: 260)

            VStack(alignment: .leading, spacing: 10) {
                Text(exercise.focus.uppercased())
                    .font(.caption.weight(.bold))
                    .tracking(1.4)
                    .foregroundStyle(settings.mochiColor.dark)
                Text(exercise.name)
                    .font(.system(size: 26, weight: .semibold, design: .rounded))
                Text(exercise.instruction)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Label(exercise.cue, systemImage: "repeat")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                HStack(spacing: 10) {
                    CountdownRing(progress: 1 - Double(left) / Double(max(total, 1)), lineWidth: 5)
                        .frame(width: 40, height: 40)
                        .overlay(Text("\(left)").font(.callout.monospacedDigit()))
                    Text("Move gently. Stop if anything hurts.")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                .padding(.top, 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct MoveContent: View {
    let left: Int
    let total: Int
    @ObservedObject private var settings = Settings.shared
    @ObservedObject private var stats = Stats.shared

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                CountdownRing(progress: 1 - Double(left) / Double(max(total, 1)))
                    .frame(width: 230, height: 230)
                MochiView(mood: .drinking, size: 160)
            }
            Text("Up you get!")
                .font(.system(size: 30, weight: .semibold, design: .rounded))
            Text("Stand up, refill your water and walk around for a bit. Look out a window while you're at it.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .frame(maxWidth: 420)
            HStack(spacing: 10) {
                Chip(symbol: "drop.fill", text: "Drink water")
                Chip(symbol: "figure.walk", text: "Walk around")
                Chip(symbol: "sun.max.fill", text: "Look outside")
            }
            if settings.waterEnabled {
                Button {
                    withAnimation(.snappy) { stats.addWater() }
                } label: {
                    Label("I drank a glass (\(stats.today.water) of \(settings.waterGoal) today)", systemImage: "drop.fill")
                        .contentTransition(.numericText(value: Double(stats.today.water)))
                }
                .glassButton(prominent: true)
                .controlSize(.large)
            }
            Text(formatClock(TimeInterval(left)))
                .font(.system(.title2, design: .rounded).monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }
}

struct Chip: View {
    let symbol: String
    let text: String

    var body: some View {
        Label(text, systemImage: symbol)
            .font(.callout)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Color.primary.opacity(0.07), in: Capsule())
    }
}

struct CountdownRing: View {
    var progress: Double
    var lineWidth: CGFloat = 10
    @ObservedObject private var settings = Settings.shared

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.primary.opacity(0.1), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.001, min(1, progress)))
                .stroke(
                    AngularGradient(colors: [settings.mochiColor.light, settings.mochiColor.base, settings.mochiColor.dark], center: .center),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 1), value: progress)
        }
    }
}

// MARK: Heads-up pill

struct WarningPill: View {
    @ObservedObject private var scheduler = Scheduler.shared

    var body: some View {
        HStack(spacing: 12) {
            MochiView(mood: .happy, size: 38)
            VStack(alignment: .leading, spacing: 1) {
                Text("\(info.title) in \(info.left)s")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                Text("Wrap up what you're doing")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            if scheduler.canSnooze {
                Button("Snooze") { scheduler.snoozeWarning() }
                    .glassButton()
            }
            Button("Start now") { scheduler.startNow() }
                .glassButton(prominent: true)
        }
        .controlSize(.small)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .glassCard(cornerRadius: 26)
        .padding(8)
        .frame(width: 400, height: 76)
    }

    private var info: (title: String, left: Int) {
        if case .warning(let plan, let left) = scheduler.state { return (plan.title, left) }
        return ("Break", 0)
    }
}
