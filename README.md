# Mochi

A tiny pink blob that lives in your Mac's menu bar and gets you off the screen.

Every so often Mochi blurs your whole screen and asks you to look far away, walks you
through a few seated neck and posture exercises, or tells you to get up, drink water and
walk around. It notices when you're on a call or watching something and waits.

Native Swift and SwiftUI. Liquid Glass on macOS 26+. No accounts, no network, no tracking.

## Install

You need the Swift toolchain (Xcode or just the Command Line Tools):

```sh
xcode-select --install   # skip if you already have Xcode
git clone https://github.com/moneytosms/mochi && cd mochi
./build.sh
```

That compiles a release build, bundles `Mochi.app`, draws the icon, ad-hoc signs it,
copies it to `/Applications` and launches it. Use `./build.sh --no-install` to only build.

## What it does

| Break | Default | What you see |
|---|---|---|
| Eyes | every 20 min, 20 s | Screen blurs, Mochi looks into the distance. The 20-20-20 rule. |
| Neck and posture | every 60 min, 2 min | Animated seated exercises, about 30 s each, rotating through 9 of them. |
| Water and walk | every 30 min, 3 min | Stand up, refill your bottle, look out a window. |

Breaks that land within 5 minutes of each other merge into one, and a long break
counts as an eye break too. Everything is adjustable in Settings.

**Smart pause.** A due break waits while:

- your camera is on (checks if any camera is in use by another app)
- something is recording from the mic (CoreAudio process list, macOS 14.2+)
- video is playing or a slideshow is up (apps hold a "keep display awake" power assertion)
- an app is full screen (optional, off by default)
- an app you've listed is in front (Zoom, FaceTime and Teams by default)
- you're mid-sentence (waits up to 15 s for a pause in typing)

**Natural breaks.** If you step away (no input for 2+ minutes, lock, or sleep) long
enough, Mochi counts it as the break and resets that timer.

**Skipping** is configurable: skip anytime, skip after a few seconds (default), or no
skipping at all. Strict mode still has an emergency exit: press Esc five times quickly.
You also get a heads-up pill 20 s before each break with Snooze and Start now.

## Project layout

```
Sources/Mochi/
  MochiApp.swift        app entry, menu bar scene
  Scheduler.swift       timers, merging, deferring, snoozes
  ActivityMonitor.swift camera, mic, video, full screen and idle detection
  Overlay.swift         full-screen blur windows, break session, heads-up pill
  BreakView.swift       break UI
  Exercises.swift       exercise catalog and the animated figure rig
  Mascot.swift          Mochi, menu bar icon, app icon
  MenuView.swift        menu bar popover
  SettingsView.swift    settings window
  Glass.swift           Liquid Glass with a fallback for older macOS
  Settings.swift        preferences
```

## Ideas

- Windows and Linux versions (the scheduler and detection logic are the parts to port)
- Focus mode integration
- Weekly stats

## License

MIT
