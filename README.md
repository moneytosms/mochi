<p align="center">
  <a href="https://moneytosms.github.io/mochi/"><img src="assets/readme/hero.svg" width="100%" alt="Mochi: a tiny pink blob in your menu bar that gets you off the screen"></a>
</p>

<p align="center">
  <a href="https://moneytosms.github.io/mochi/"><b>Website</b></a> ·
  <a href="https://moneytosms.github.io/mochi/#try"><b>Try a break in your browser</b></a> ·
  <a href="https://github.com/moneytosms/mochi/releases/latest"><b>Download</b></a>
</p>

<p align="center">
  <a href="https://moneytosms.github.io/mochi/#film"><img src="assets/readme/mochi-film.gif" width="720" alt="Mochi's 22-second film: Mochi blinks, the menu opens, the screen blurs for an eye break, a neck stretch, then a water break"></a>
</p>

Every so often Mochi blurs your screen and asks you to look far away, walks you through a
few seated neck and posture stretches, or sends you off to drink water and walk around.
It notices when you're on a call or watching something and waits.

Native Swift and SwiftUI, Liquid Glass on macOS 26+, a few megabytes on disk, macOS 14 or later.
No accounts, no network, no tracking.

## Install

**Homebrew**

```sh
brew install --cask moneytosms/tap/mochi
```

Updates come through `brew upgrade` like any other app.

**DMG:** grab `Mochi.dmg` from [Releases](https://github.com/moneytosms/mochi/releases/latest)
and drag Mochi to Applications. It isn't notarized yet, so the first time, right-click it
and choose Open.

**From source** (Xcode or just the Command Line Tools):

```sh
git clone https://github.com/moneytosms/mochi && cd mochi
bash build.sh            # builds, installs to /Applications, launches
```

## What it does

| Break | Default | What you see |
|---|---|---|
| Eyes | every 20 min, 20 s | Screen blurs, Mochi looks into the distance and breathes with you |
| Neck & posture | every 60 min, 2 min | Animated seated exercises, about 30 s each, from a set of 9 |
| Water & walk | every 30 min, 3 min | Stand up, refill your bottle, log the glass |

Breaks due within 5 minutes of each other merge into one. Everything below is a switch in Settings.

- **Smart pause.** Waits while your camera or mic is in use, video is playing, a chosen app
  is in front, or you're mid-sentence. Optionally while an app is full screen.
- **Time away counts.** Idle, locked or asleep long enough resets that break.
- **Skipping your way.** Anytime, after a few seconds, or never (Esc five times is the emergency exit).
- **Break screen.** Adjustable blur, dim and tint, floating glass bubbles, with a live preview.
- **Breathing guide.** Calm 4-6, box 4-4-4-4 or 4-7-8 during eye breaks.
- **Mochi's lines.** A small one-liner on each break, and some pride when you keep a streak.
- **Water tracker.** A daily goal with +1 in the menu and on move breaks.
- **Work hours.** Only active on the days and hours you pick.
- **This week.** Breaks taken and skipped, per day, in the menu.
- **Dock or menu bar.** Shows in the Dock by default; turn it off for menu-bar-only.

## Releasing

Push a tag and GitHub Actions builds a universal `Mochi.dmg`, attaches it to a release,
and publishes the updated cask to [moneytosms/homebrew-tap](https://github.com/moneytosms/homebrew-tap):

```sh
git tag v0.2.0 && git push origin v0.2.0
```

The cask comes from `packaging/mochi.rb.template`; the workflow fills in the version and checksum.

## Project layout

```
Sources/Mochi/
  MochiApp.swift        app entry, menu bar scene, Dock behavior
  Scheduler.swift       timers, merging, deferring, snoozes, work hours
  ActivityMonitor.swift camera, mic, video, full screen and idle detection
  Stats.swift           breaks, water and streak (last 14 days)
  Overlay.swift         full-screen blur windows, break session, Mochi's lines, heads-up pill
  BreakView.swift       break screen UI, breathing guide
  Exercises.swift       exercise catalog and the animated figure
  Mascot.swift          Mochi, menu bar icon, app icon
  MenuView.swift        menu bar popover, water row, week chart
  SettingsView.swift    settings window and pages
  Controls.swift        glass rows, pill steppers, chips, day picker, backdrop
  Glass.swift           Liquid Glass with a fallback for older macOS
  Settings.swift        preferences
site/                   the website, plain HTML; .github/workflows/pages.yml publishes it
```

## License

MIT
