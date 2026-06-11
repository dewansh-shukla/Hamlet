# Hamlet 🌲

**Tend your hamlet. One focus session at a time.**

Hamlet is a macOS menu bar app that turns consistent, focused work into a growing emoji village. Every minute you spend in a productive app earns focus time; enough focus time unlocks buildings — a hut, a house, a well, a windmill, and eventually a castle. Skip a day and your hamlet shows it: smoke stops rising, gardens wilt. Come back and it restores.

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

## Privacy

- **100% local.** State is a single JSON file at `~/Library/Application Support/Hamlet/state.json`.
- **No network requests, no telemetry, no accounts.**
- **No special macOS permissions required.** Hamlet uses `NSWorkspace.shared.frontmostApplication` (permission-free) and `CGEventSource.secondsSinceLastEventType` (permission-free) — no accessibility, no screen recording, no input monitoring.
- **Never reads keystrokes or screen content.** The only data captured is: the bundle ID of the frontmost app, and the number of seconds since the last user input event.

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

To launch at login, drag `.build/release/Hamlet` into **System Settings → General → Login Items**.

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
