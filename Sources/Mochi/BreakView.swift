import SwiftUI

struct BreakView: View {
    @ObservedObject var session: BreakSession
    let isPrimary: Bool
    @ObservedObject private var settings = Settings.shared
    @State private var appeared = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.22).ignoresSafeArea()
            RadialGradient(colors: [settings.mochiColor.base.opacity(0.22), .clear],
                           center: .center, startRadius: 0, endRadius: 650)
                .ignoresSafeArea()

            if isPrimary { card } else { secondary }
        }
        .opacity(appeared ? 1 : 0)
        .scaleEffect(appeared ? 1 : 0.96)
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) { appeared = true }
        }
    }

    // MARK: Main display

    private var card: some View {
        VStack(spacing: 22) {
            header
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

// MARK: Segment content

struct EyeContent: View {
    let left: Int
    let total: Int

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                CountdownRing(progress: 1 - Double(left) / Double(max(total, 1)))
                    .frame(width: 230, height: 230)
                MochiView(mood: .lookingAway, size: 160)
            }
            Text("Look far away")
                .font(.system(size: 30, weight: .semibold, design: .rounded))
            Text("Find something at least 20 feet (6 m) away and let your eyes go soft. Blink slowly a few times.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .frame(maxWidth: 420)
            Text("\(left)s")
                .font(.system(.title2, design: .rounded).monospacedDigit())
                .foregroundStyle(.secondary)
        }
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
