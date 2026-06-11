# ADHD Killer — Design Spec

**Date:** 2026-06-11
**Status:** Approved by user (brainstorming session)
**Target:** macOS menu bar app, Swift + SwiftUI, open-source-ready (MIT)

## 1. Concept

An always-running macOS menu bar app that gamifies focus for ADHD users. The app
automatically tracks the frontmost application; productive time grows a persistent
emoji village, while distraction and idle days cause gentle, recoverable decay.
Clicking the menu bar icon opens a popover showing the village, streak, and today's
progress. All data stays local. No accounts, no network.

## 2. Game Mechanics

### Focus points
- 1 point per minute spent in a productive frontmost app **with recent input**.
- A minute earns only if a keyboard/mouse/scroll event occurred within the last
  3 minutes (rolling input-recency check via `CGEventSource.secondsSinceLastEventType`).
- Passive-but-frontmost productive time (e.g. watching a tutorial, reading) earns
  at **half rate** after 3 minutes without input; full rate resumes on input.
- Distracting apps earn 0 points and advance the decay meter.
- Neutral apps earn 0 points and do not advance decay.

### Buildings
- Buildings unlock at cumulative lifetime focus thresholds:
  30m hut → 1h house → 2h well → 3h windmill → 5h farm → 8h market →
  12h church → 18h tower → 24h harbor → 36h castle → (extendable table).
- Unlocked buildings are permanent. Village layout is a deterministic grid;
  new buildings are placed automatically.
- User names the village on first run.

### Gentle decay
- Triggered by distracting-dominated or idle days (< 30 min focus).
- Decay stages (visual only, nothing is ever destroyed):
  1. Chimney smoke stops
  2. Gardens wilt (🌷 → 🥀), fields fade
  3. Villagers hide, village desaturates
- One good day (≥ 2h focus) fully restores all stages.

### Streak
- Consecutive days with ≥ 1h focus. Displayed with 🔥 in popover.
- Day boundary rolls at 4:00 AM local time (night-owl friendly).

## 3. Classification

- Apps classified by bundle ID: `productive` / `distracting` / `neutral`.
- Ships with sensible defaults (editors, terminals, design tools = productive;
  social media, video entertainment = distracting; everything else neutral).
- User overrides any app from the popover ("Classify app" — shows current
  frontmost app for one-tap correction). Overrides persist and win over defaults.

## 4. Architecture

Four units, one-way dependency flow:

| Unit | Responsibility | Depends on |
|------|----------------|-----------|
| `AppTracker` | Polls `NSWorkspace.frontmostApplication` every 5s; reads idle time via `CGEventSource`; emits `(bundleID, tick, secondsSinceInput)` events | macOS APIs only |
| `Classifier` | Maps bundle ID → category; merges defaults JSON with user overrides | — |
| `GameEngine` | Pure logic: consumes classified ticks → points, building unlocks, decay stages, streaks, day rollover. No I/O, no UI | Classifier types |
| `UI` | Menu bar item (`MenuBarExtra`) + SwiftUI popover rendering `GameEngine` state | GameEngine |

**Storage:** single JSON state file at
`~/Library/Application Support/ADHDKiller/state.json`, saved every 60s and on quit.
Defaults classification list bundled as a resource JSON. No database in v1.

**Data flow:** 5s timer → AppTracker reads frontmost + idle → Classifier labels →
GameEngine accumulates and fires events (building unlocked, decay change, streak
change) → UI re-renders via `@Observable` state → periodic JSON persist.

## 5. UI & Animations (full-fledged)

The popover is the product's face — polished, alive, native-feeling.

### Popover layout (validated via mockup)
- Header: village name + day count + 🔥 streak
- Village view: emoji grid on gradient sky background
- Live status pill: pulsing dot + current app + minutes today
- Today's progress bar + "next building at Xh" teaser
- Footer: Settings · History · Classify app

### Animations (SwiftUI)
- **Building unlock:** new building pops in with spring scale + bounce, brief
  emoji-confetti burst, menu bar icon does a one-shot bounce. The unlock moment
  is the core dopamine hit — must feel celebratory.
- **Ambient life** (via `TimelineView` loops): clouds drift slowly across sky;
  water emojis shimmer (subtle x-offset oscillation); chimney smoke puffs rise
  and fade when village is healthy.
- **Day/night cycle:** sky gradient follows real local time (dawn/day/dusk/night
  palettes); ☀️/🌙 positioned accordingly.
- **Decay transitions:** stages fade in/out with slow cross-dissolve +
  desaturation — melancholy, not alarming.
- **Streak flame:** subtle pulse; grows slightly with streak length.
- **Status dot:** breathing pulse, green when earning, gray when not.
- **Progress bar:** animated gradient fill; smooth width transitions.
- **Popover open:** content staggers in (header → village → stats) with springs.
- All animations respect `accessibilityReduceMotion`.

### Menu bar icon
- Compact: tree/village glyph + level number.
- Icon state reflects village health (normal / faded variant during decay).

## 6. Edge Cases

- **Sleep / lid close:** paused — no points, no decay accrual.
- **AFK farming:** input-recency rule stops earning 3 min after last input.
- **Intentional cheating** (typing nonsense to farm): explicitly not defended
  against — self-accountability game, cheating only cheats your own village.
- **Day rollover at 4 AM**, not midnight.
- **Permissions:** none required — `NSWorkspace` frontmost app and
  `CGEventSource` idle time are both permission-free. No screen recording,
  no accessibility access, no input content captured.

## 7. Testing

- `GameEngine` is pure logic — comprehensive unit tests: point accrual rules
  (full/half/zero rate), threshold unlocks, decay stage transitions, restore
  rule, streak logic, 4 AM rollover, state serialization round-trip.
- `Classifier` unit tests: default mapping, override precedence.
- `AppTracker` and UI are thin wrappers — manual verification.

## 8. Out of Scope (v1)

- Browser tab-level / window-title tracking
- Git commit detection ("bonus harvest" — v2 idea)
- Notifications, achievements, sounds
- Multi-device sync, accounts, any networking
- Windows/Linux ports (revisit if open source traction)

## 9. Open Source Readiness

- MIT license, README with screenshots/GIFs, defaults list designed for
  community PRs (plain JSON), no telemetry.
