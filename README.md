# Hamlet 🌲

**Tend your hamlet. One focus session at a time.**

Hamlet is a macOS menu bar app that turns consistent, focused work into a growing emoji village. Every minute you spend in a productive app earns focus time; enough focus time unlocks buildings — a hut, a house, a well, a windmill, and eventually a castle. Skip a day and your hamlet shows it: smoke stops rising, gardens wilt. Come back and it restores.

In v2, your village comes to life in a **SpriteKit window**: wandering villagers, real-time day/night lighting that follows your clock, weather effects (chimney smoke, falling leaves), and fireworks when you unlock a new building. A separate **Settings window** gives you per-app usage history, a classification manager, and 30/90-day trend charts.

Built because timers and todo apps require you to *remember to use them*. Hamlet watches passively — you just open your code editor or notes app and work. At a glance from the menu bar you can see whether you've been consistent this week, without any setup, accounts, or willpower tax.

<!-- Add a real screenshot: docs/screenshot.png -->
![Hamlet popover](docs/screenshot.png)

---

## How it works

### Focus minutes

| Condition | Rate |
|---|---|
| Active in a productive app, input in last 3 min | Full (1 min earned / min) |
| Active in a productive app, no recent input | Half rate (passive reading/watching) |
| Active in a distracting app | No earning; distracting time tracked |
| Neutral app | No change |

Input recency is checked via `CGEventSource` (seconds since last user input). No keystrokes or content are ever read.

### Buildings

Buildings unlock as your **cumulative lifetime focus minutes** cross thresholds. They are never removed.

| Building | Emoji | Minutes needed |
|---|---|---|
| Hut | 🛖 | 30 |
| House | 🏠 | 60 |
| Well | ⛲ | 120 |
| Windmill | 🌬️ | 180 |
| Farm | 🌾 | 300 |
| Market | 🏪 | 480 |
| Church | ⛪ | 720 |
| Tower | 🗼 | 1 080 |
| Harbor | ⛵ | 1 440 |
| Castle | 🏰 | 2 160 (36 h) |

A farmer (🧑‍🌾) appears in the village center once you have at least two buildings and your hamlet is healthy.

### Gentle decay

Consistency matters more than volume. At each day rollover (4 AM) the engine looks at yesterday's focus minutes:

| Yesterday | Effect |
|---|---|
| ≥ 2 h (120 min) | Decay fully restored to stage 0 |
| 30 – 119 min | Stage unchanged |
| < 30 min | Stage +1 |
| Distracting-dominated (≥ 1 h distracting and > 2× your focus time) | Stage +1 |
| Day skipped entirely | Stage +1 per missed day |

Decay has four stages (0–3). As it rises, flowers wilt (🌷 → 🥀) and fields brown (🌿 → 🍂). **Buildings are never destroyed.** One solid 2-hour day resets everything back to stage 0.

### Streaks

A 🔥 streak increments each day you hit **60 focus minutes** (1 h) with no missed days. Missing a day resets the streak to 0. The day boundary is 4 AM — night-owl sessions count toward the previous game day.

---

## The village window

Click **Village** in the popover footer to open the SpriteKit window. It renders a live view of your hamlet:

- **Drag to pan** the scene; **scroll to zoom** in and out (clamped to 0.5–2×).
- **Villagers** (🧑‍🌾 👩‍🌾 …) wander between buildings — one villager per two buildings unlocked.
- **Chimney smoke** rises from every building when your village is healthy (decay stage 0).
- **Falling leaves** (🍂) blow across the scene during decay (stage 2+), and colours desaturate as the hamlet deteriorates.
- **Fireworks** burst above a building the moment you unlock it.
- **Day/night lighting** follows your system clock: soft orange at dawn, clear during the day, purple at dusk, deep blue-black at night (with warm window glows on buildings).

---

## Usage history & settings

Click **Settings** in the popover footer to open the Settings window. It has four panes:

### Usage History
Per-app daily tracking for **all categories** — productive, distracting, and neutral apps are all recorded. Use the day picker to browse any of the last 90 days. A footer shows focus / distracting / neutral totals for the selected day.

Data retention: **daily per-app breakdowns are kept for 90 days**; lifetime totals per app are kept forever and are never pruned.

### Apps
Every app Hamlet has ever seen, sorted by lifetime usage. Use the search box to filter. Change any app's category with the inline picker — the reclassification applies **retroactively**: History totals and Charts recompute immediately using the new category.

### Charts
A stacked bar chart of **focus vs. distracting minutes** over the last 30 or 90 days (toggle at the top right). Useful for spotting weekly patterns or long-term drift.

### General
- **Launch at login** via `SMAppService` (requires running as an `.app` bundle — a warning appears if you toggle this on a bare binary).
- **Game rules** reference (day boundary, input recency window, retention period).
- **Reset village** — deletes all buildings, streaks, usage history, and app overrides with a confirmation dialog. This cannot be undone.

**Privacy note:** usage history lives in the same local `state.json` as your village. Nothing leaves the machine.

---

## Privacy

- **100% local.** State is a single JSON file at `~/Library/Application Support/Hamlet/state.json`.
- **No network requests, no telemetry, no accounts.**
- **No special macOS permissions required.** Hamlet uses `NSWorkspace.shared.frontmostApplication` (permission-free) and `CGEventSource.secondsSinceLastEventType` (permission-free) — no accessibility, no screen recording, no input monitoring.
- **Never reads keystrokes or screen content.** The only data captured is: the bundle ID of the frontmost app, the number of seconds since the last user input event, and per-app usage durations (stored locally, 90-day daily retention).

---

## Install

**Requirements:** macOS 14 Sonoma or later, Xcode Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/dewansh-shukla/Hamlet
cd Hamlet
swift build -c release
```

Then run the compiled binary directly — it will appear as a 🌲 icon in your menu bar:

```bash
.build/release/Hamlet
```

For development (faster iteration, no release optimisations):

```bash
swift run Hamlet
```

To launch at login, drag `.build/release/Hamlet` into **System Settings → General → Login Items** (the in-app toggle under **Settings → General** only works when Hamlet runs as an `.app` bundle).

---

## App classification

Hamlet classifies every frontmost app as **productive**, **distracting**, or **neutral** using a bundled defaults file at:

```
Sources/Hamlet/Resources/default-classifications.json
```

Current defaults include common developer tools (VS Code, Xcode, Zed, Warp, iTerm2, Obsidian, Figma …) as productive, and entertainment apps (TV, Spotify, Discord, Steam, Netflix …) as distracting. Everything else is neutral — it neither earns nor costs.

**One-click overrides:** Open the Hamlet popover and use the 🏷️ menu in the footer to classify whatever app you're currently using. Overrides are stored in `state.json` alongside your village data and take immediate effect.

**PRs to expand the defaults are especially welcome.** If a tool you use daily is missing, add its bundle ID to `default-classifications.json` and open a pull request.

---

## Contributing

```bash
swift test          # run the unit test suite (pure game engine, no macOS APIs)
swift build         # verify it compiles
```

The game engine (`Sources/Hamlet/Engine/`) is pure Swift with no platform dependencies and is fully unit-tested. UI code lives in `Sources/Hamlet/UI/` and requires macOS 14+.

Good first contributions:
- Add bundle IDs to `default-classifications.json`
- Add more buildings beyond the castle
- Improve the village grid layout or ambient animations

Please open an issue before large refactors so we can align on direction.

---

## License

MIT — see [LICENSE](LICENSE).
