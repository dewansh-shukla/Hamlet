# Hamlet v2 — SpriteKit Village + Usage Tracking Design Spec

**Date:** 2026-06-12
**Status:** Approved by user (brainstorming session)
**Builds on:** v1 (`2026-06-11-adhd-killer-design.md`), app since renamed Hamlet

## 1. Scope

Two subsystems shipped as one release:

1. **SpriteKit village** — a dedicated, resizable game window with living
   villagers, camera pan/zoom, particles, and day/night lighting. The menu bar
   popover slims down to a quick-status panel.
2. **Per-app usage tracking + Settings window** — record how long every app is
   used each day, browsable in a Settings window with history, a classification
   manager, charts, and general preferences.

Out of scope (v2): sound, multi-monitor awareness, browser tab tracking,
building purchase/placement choices (layout stays automatic), iCloud sync.

## 2. Per-App Usage Tracking (data layer)

### Tick enrichment
`Tick` gains `bundleID: String?` and `appName: String?`. `AppController`
passes them from `FrontmostSnapshot`. The engine stays pure.

### UsageLog
New Codable struct embedded in `GameState`:

```swift
struct UsageLog: Codable, Equatable {
    var daily: [String: [String: Double]]   // dayKey → bundleID → seconds
    var appNames: [String: String]          // bundleID → last-seen display name
    var lifetime: [String: Double]          // bundleID → total seconds, never pruned
}
```

- Every tick with a non-nil bundleID adds `tickSeconds` to
  `daily[currentDayKey][bundleID]` and `lifetime[bundleID]`, and refreshes
  `appNames[bundleID]` — regardless of category (neutral apps are tracked too;
  the user asked for a complete record).
- **Retention:** at day rollover, `daily` entries with dayKey older than
  90 game-days are removed. `lifetime` and `appNames` are never pruned.
- Derived helpers on UsageLog: `seconds(on dayKey:)` → `[(bundleID, seconds)]`
  sorted descending; `dayTotals(on:classifier:)` → (focus, distracting,
  neutral) second sums. Classifier is passed in; UsageLog stores no categories
  (categories can change retroactively via overrides — totals always reflect
  current classification).

### Migration
`PersistedData`/`GameState` must decode v1 files: `usage` decodes via
`decodeIfPresent` with empty default. A v1 fixture JSON is checked into the
test bundle and covered by a unit test. No version field needed yet.

## 3. SpriteKit Village Window

### Hosting
- New `Window("Village", id: "village")` SwiftUI scene hosting
  `SpriteView(scene:)`, default 800×560, resizable. Opened via popover button
  (`openWindow`). Closing the window does not quit the app.

### ScenePlan (pure, tested)
`ScenePlan.make(state:) -> ScenePlan` computes everything testable:

```swift
struct ScenePlan: Equatable {
    struct Placement: Equatable {
        let building: Building
        let position: CGPoint     // scene coords, deterministic per index
    }
    let placements: [Placement]
    let villagerCount: Int        // unlockedBuildings.count / 2
    let showSmoke: Bool           // decayStage == 0 && buildings ≥ 1
    let showLeaves: Bool          // decayStage ≥ 2
    let desaturation: Double      // 0.0 healthy … 0.6 at stage 3
}
```

Positions come from a fixed table of 10 scattered slots (organic layout, not a
grid) in a 1000×700 virtual scene rect: land zone in the middle band, water
strip at the bottom, tree line at the top.

### VillageScene (thin SKScene)
- `sync(state:)` diffs current plan against displayed plan: adds new building
  nodes (emoji `SKLabelNode`, fontSize ~64, drop-shadow child node) with a
  spring pop-in `SKAction` + fireworks emitter; updates villagers, smoke,
  leaves, desaturation.
- **Villagers:** emoji SKLabelNodes (🧑‍🌾 variants), each runs a forever
  `SKAction` loop: walk to a random building's position ± offset (move with
  ease, flip xScale by direction), pause with a small bob, repeat.
- **Camera:** `SKCameraNode`. Drag pans (NSPanGestureRecognizer or mouseDragged),
  scroll wheel zooms, zoom clamped 0.5×–2.0×, pan clamped to scene rect.
- **Particles:** all `SKEmitterNode` configured in code (no .sks files):
  - chimney smoke above each building when `showSmoke`
  - one-shot fireworks burst on building unlock
  - falling leaves scene-wide when `showLeaves`
- **Day/night:** full-scene overlay rectangle color-keyed to real hour reusing
  v1 `SkyPhase` (dawn warm orange α0.15, day clear α0, dusk purple α0.2,
  night blue α0.35) + small warm yellow glow dots near buildings at night.
  Background sky/land/water painted with flat color regions + scattered tree
  emoji nodes.
- **Decay:** desaturation via scene-wide `SKEffectNode` with
  `CIColorControls(saturation:)` driven by `plan.desaturation`; smoke/leaves
  per plan flags.
- Scene re-syncs when AppController state changes (observation in the hosting
  view) — not on a polling timer. Ambient motion runs on SKActions internally.

## 4. Settings Window

`Window("Settings", id: "settings")`, ~720×480, NavigationSplitView sidebar
with 4 sections:

1. **Usage history** — date picker (game days with data; default today,
   updating live), table rows: category color dot (green/red/gray), app name,
   duration ("1h 23m"). Sorted by duration desc. Footer: day totals — focus,
   distracting, neutral.
2. **Apps (classification manager)** — every bundleID in `usage.lifetime`,
   columns: app name, lifetime duration, category `Picker`
   (productive/distracting/neutral). Picker writes
   `classifier.setOverride` + save. Search field filters by name.
3. **Charts** — Swift Charts `BarMark`: x = day, y = minutes, two series
   (focus green, distracting red), segmented control 30/90 days. Data from
   `usage.dayTotals` per day.
4. **General** — Launch at login toggle (`SMAppService.mainApp`), Reset
   village button (destructive confirm dialog: type-name-to-confirm replaced
   by standard confirmation alert with village name in message; deletes
   state.json and reinitializes in-memory state).

## 5. Popover Slim-Down

Keep: header (name · Day N · 🔥 streak), compact emoji village strip (current
5×5 grid view stays as the at-a-glance preview), status pill, progress bar.
Footer becomes: 🎮 Village · ⚙️ Settings · 🏷️ classify menu · Quit.
`openWindow` environment opens the two windows. History view (popover) is
removed — superseded by the Settings usage history.

## 6. Architecture & Data Flow

```
AppTracker (unchanged)
  → AppController.tick builds Tick{date, category, secondsSinceInput, bundleID, appName}
  → GameEngine.process: accrual + rollover + usage recording + 90-day pruning
  → GameState (incl. UsageLog) → StateStore JSON (unchanged single file)
  → observed by: PopoverView, SettingsView, VillageWindow (ScenePlan → VillageScene.sync)
```

Engine stays the only writer of game/usage state; classifier overrides remain
in PersistedData. Usage adds roughly a few KB per day to state.json — fine for
JSON for ≥ a year of 90-day retention.

## 7. Error Handling & Edge Cases

- v1 state file → decodes with empty usage (migration test).
- Unknown/nil bundleID ticks → no usage recorded, accrual unchanged.
- App display names can change → `appNames` stores last seen.
- Reset village → also clears usage + overrides (full fresh start), single
  confirmation alert.
- Settings/Village windows open with no data → empty states ("No usage
  recorded yet", village shows terrain only).
- Window scenes on macOS 14: activation policy stays `.accessory`; windows
  shown via openWindow still appear without a Dock icon.

## 8. Testing

- **Engine:** usage recording per tick (incl. neutral apps, nil bundleID skip),
  lifetime accumulation, appNames refresh, 90-day pruning at rollover,
  v1-fixture migration decode, dayTotals/seconds helpers with overrides applied.
- **ScenePlan:** deterministic placements, villager count rule, smoke/leaves/
  desaturation flags per decay stage.
- **Manual:** SpriteKit visuals, camera feel, particles, charts, launch-at-login.

## 9. Existing-Code Touchpoints

- `Tick` struct + `GameEngine.process` signature (additive fields).
- `GameState` (+usage), `StateStore` (no change), `AppController.tick`
  (pass-through fields), `PopoverView` (slim), `HistoryView` (deleted),
  `HamletApp` (two new Window scenes).
- v1 emoji `VillageView`/`VillageRenderer` kept for popover preview.
