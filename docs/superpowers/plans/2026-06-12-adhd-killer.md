# ADHD Killer Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** macOS menu bar app that auto-tracks focus and grows a persistent animated emoji village (spec: `docs/superpowers/specs/2026-06-11-adhd-killer-design.md`).

**Architecture:** Swift Package Manager executable. Pure-logic core (`GameEngine`, `Classifier`, `VillageRenderer` — fully unit tested) fed by a thin `AppTracker` (NSWorkspace + CGEventSource polling), rendered by SwiftUI `MenuBarExtra` popover, persisted to one JSON file.

**Tech Stack:** Swift 5.9+, SwiftUI (macOS 14+ for `@Observable` / `MenuBarExtra`), XCTest, no third-party dependencies.

---

## File Structure

```
Package.swift
Sources/ADHDKiller/
  ADHDKillerApp.swift          # @main, MenuBarExtra, activation policy
  AppController.swift          # glue: timer → tracker → classifier → engine → store
  Engine/
    GameState.swift            # Codable state + DayRecord
    Buildings.swift            # ordered threshold table
    GameEngine.swift           # pure tick processing (accrual, rollover, decay, streak)
  Tracking/
    AppTracker.swift           # NSWorkspace frontmost + idle seconds
    Classifier.swift           # bundle ID → category (defaults + overrides)
  Storage/
    StateStore.swift           # JSON load/save in Application Support
  UI/
    VillageRenderer.swift      # pure: state + hour → emoji grid + sky palette
    VillageView.swift          # animated village (clouds, shimmer, day/night, decay)
    PopoverView.swift          # header, status pill, progress, footer, celebration
    OnboardingView.swift       # first-run village naming
    HistoryView.swift          # daily history list
  Resources/
    default-classifications.json
Tests/ADHDKillerTests/
  GameEngineTests.swift
  ClassifierTests.swift
  VillageRendererTests.swift
  StateStoreTests.swift
LICENSE, README.md
```

---

### Task 1: SPM scaffold

**Files:**
- Create: `Package.swift`
- Create: `Sources/ADHDKiller/ADHDKillerApp.swift`
- Create: `Sources/ADHDKiller/Resources/default-classifications.json`
- Create: `Tests/ADHDKillerTests/GameEngineTests.swift` (placeholder test)

- [ ] **Step 1: Write Package.swift**

```swift
// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "ADHDKiller",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "ADHDKiller",
            path: "Sources/ADHDKiller",
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "ADHDKillerTests",
            dependencies: ["ADHDKiller"],
            path: "Tests/ADHDKillerTests"
        ),
    ]
)
```

- [ ] **Step 2: Write minimal app entry**

```swift
// Sources/ADHDKiller/ADHDKillerApp.swift
import SwiftUI

@main
struct ADHDKillerApp: App {
    init() {
        // Menu-bar-only app: no Dock icon, no app switcher entry.
        NSApplication.shared.setActivationPolicy(.accessory)
    }

    var body: some Scene {
        MenuBarExtra("ADHD Killer", systemImage: "tree") {
            Text("Hello, village")
                .padding()
        }
        .menuBarExtraStyle(.window)
    }
}
```

- [ ] **Step 3: Write seed resource JSON**

```json
{
  "productive": [
    "com.microsoft.VSCode", "com.apple.dt.Xcode", "com.googlecode.iterm2",
    "com.apple.Terminal", "dev.warp.Warp-Stable", "com.jetbrains.intellij",
    "com.figma.Desktop", "md.obsidian", "com.apple.Notes", "notion.id",
    "com.sublimetext.4", "com.todesktop.230313mzl4w4u92", "dev.zed.Zed"
  ],
  "distracting": [
    "com.apple.TV", "com.spotify.client", "com.hnc.Discord",
    "ru.keepcoder.Telegram", "net.whatsapp.WhatsApp", "com.apple.Music",
    "com.valvesoftware.steam", "tv.twitch", "com.netflix.Netflix"
  ]
}
```

- [ ] **Step 4: Placeholder test so test target compiles**

```swift
// Tests/ADHDKillerTests/GameEngineTests.swift
import XCTest
@testable import ADHDKiller

final class GameEngineTests: XCTestCase {
    func testScaffold() { XCTAssertTrue(true) }
}
```

- [ ] **Step 5: Verify build + tests**

Run: `swift build && swift test`
Expected: build succeeds, 1 test passes.

- [ ] **Step 6: Commit**

```bash
git add -A && git commit -m "chore: SPM scaffold with menu bar stub"
```

---

### Task 2: GameState + Buildings table

**Files:**
- Create: `Sources/ADHDKiller/Engine/GameState.swift`
- Create: `Sources/ADHDKiller/Engine/Buildings.swift`
- Modify: `Tests/ADHDKillerTests/GameEngineTests.swift`

- [ ] **Step 1: Write failing tests**

Replace `testScaffold` with:

```swift
import XCTest
@testable import ADHDKiller

final class GameEngineTests: XCTestCase {
    func testGameStateCodableRoundTrip() throws {
        var s = GameState.initial(dayKey: "2026-06-12")
        s.villageName = "Riverwood"
        s.totalEarnedSeconds = 3600
        s.history = [DayRecord(dayKey: "2026-06-11", focusMinutes: 75)]
        let data = try JSONEncoder().encode(s)
        let back = try JSONDecoder().decode(GameState.self, from: data)
        XCTAssertEqual(s, back)
    }

    func testUnlockedBuildingsDerivedFromTotal() {
        var s = GameState.initial(dayKey: "2026-06-12")
        s.totalEarnedSeconds = 0
        XCTAssertEqual(s.unlockedBuildings.count, 0)
        s.totalEarnedSeconds = 30 * 60        // 30 min → hut
        XCTAssertEqual(s.unlockedBuildings.map(\.emoji), ["🛖"])
        s.totalEarnedSeconds = 180 * 60       // 3h → hut, house, well, windmill
        XCTAssertEqual(s.unlockedBuildings.count, 4)
    }

    func testNextBuildingTeaser() {
        var s = GameState.initial(dayKey: "2026-06-12")
        s.totalEarnedSeconds = 30 * 60
        XCTAssertEqual(s.nextBuilding?.name, "House")
    }
}
```

- [ ] **Step 2: Run tests, verify fail**

Run: `swift test`
Expected: FAIL — `GameState` not defined.

- [ ] **Step 3: Implement Buildings**

```swift
// Sources/ADHDKiller/Engine/Buildings.swift
struct Building: Codable, Equatable, Identifiable {
    let name: String
    let emoji: String
    let thresholdMinutes: Int   // cumulative lifetime focus minutes
    var id: String { name }
}

enum Buildings {
    /// Ordered by threshold. Unlocked set is always a prefix of this list.
    static let all: [Building] = [
        Building(name: "Hut",      emoji: "🛖", thresholdMinutes: 30),
        Building(name: "House",    emoji: "🏠", thresholdMinutes: 60),
        Building(name: "Well",     emoji: "⛲", thresholdMinutes: 120),
        Building(name: "Windmill", emoji: "🌬️", thresholdMinutes: 180),
        Building(name: "Farm",     emoji: "🌾", thresholdMinutes: 300),
        Building(name: "Market",   emoji: "🏪", thresholdMinutes: 480),
        Building(name: "Church",   emoji: "⛪", thresholdMinutes: 720),
        Building(name: "Tower",    emoji: "🗼", thresholdMinutes: 1080),
        Building(name: "Harbor",   emoji: "⛵", thresholdMinutes: 1440),
        Building(name: "Castle",   emoji: "🏰", thresholdMinutes: 2160),
    ]
}
```

- [ ] **Step 4: Implement GameState**

```swift
// Sources/ADHDKiller/Engine/GameState.swift
import Foundation

struct DayRecord: Codable, Equatable {
    let dayKey: String      // "yyyy-MM-dd" of game day (4 AM boundary)
    let focusMinutes: Int
}

struct GameState: Codable, Equatable {
    var villageName: String?
    var totalEarnedSeconds: Double
    var earnedSecondsToday: Double
    var distractingSecondsToday: Double
    var streak: Int
    var decayStage: Int          // 0 healthy … 3 max fade
    var currentDayKey: String
    var history: [DayRecord]

    static func initial(dayKey: String) -> GameState {
        GameState(villageName: nil, totalEarnedSeconds: 0, earnedSecondsToday: 0,
                  distractingSecondsToday: 0, streak: 0, decayStage: 0,
                  currentDayKey: dayKey, history: [])
    }

    var totalFocusMinutes: Int { Int(totalEarnedSeconds / 60) }
    var todayFocusMinutes: Int { Int(earnedSecondsToday / 60) }

    var unlockedBuildings: [Building] {
        Buildings.all.prefix { $0.thresholdMinutes <= totalFocusMinutes }.map { $0 }
    }
    var nextBuilding: Building? {
        Buildings.all.first { $0.thresholdMinutes > totalFocusMinutes }
    }
    var dayNumber: Int { history.count + 1 }
}
```

- [ ] **Step 5: Run tests, verify pass**

Run: `swift test` — Expected: PASS (3 tests).

- [ ] **Step 6: Commit**

```bash
git add -A && git commit -m "feat: game state model and building threshold table"
```

---

### Task 3: GameEngine — point accrual

**Files:**
- Create: `Sources/ADHDKiller/Engine/GameEngine.swift`
- Modify: `Tests/ADHDKillerTests/GameEngineTests.swift`

- [ ] **Step 1: Write failing tests** (append to GameEngineTests)

```swift
    // MARK: accrual

    private func date(_ s: String) -> Date {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        f.timeZone = .current
        return f.date(from: s)!
    }

    func testProductiveWithRecentInputEarnsFullRate() {
        let s = GameState.initial(dayKey: "2026-06-12")
        let tick = Tick(date: date("2026-06-12 10:00:00"), category: .productive, secondsSinceInput: 10)
        let (next, events) = GameEngine.process(s, tick: tick)
        XCTAssertEqual(next.earnedSecondsToday, 5, accuracy: 0.01)
        XCTAssertEqual(next.totalEarnedSeconds, 5, accuracy: 0.01)
        XCTAssertTrue(events.isEmpty)
    }

    func testProductiveWithStaleInputEarnsHalfRate() {
        let s = GameState.initial(dayKey: "2026-06-12")
        let tick = Tick(date: date("2026-06-12 10:00:00"), category: .productive, secondsSinceInput: 200)
        let (next, _) = GameEngine.process(s, tick: tick)
        XCTAssertEqual(next.earnedSecondsToday, 2.5, accuracy: 0.01)
    }

    func testDistractingEarnsNothingAndCounts() {
        let s = GameState.initial(dayKey: "2026-06-12")
        let tick = Tick(date: date("2026-06-12 10:00:00"), category: .distracting, secondsSinceInput: 5)
        let (next, _) = GameEngine.process(s, tick: tick)
        XCTAssertEqual(next.earnedSecondsToday, 0)
        XCTAssertEqual(next.distractingSecondsToday, 5)
    }

    func testNeutralEarnsNothing() {
        let s = GameState.initial(dayKey: "2026-06-12")
        let (next, _) = GameEngine.process(s, tick: Tick(date: date("2026-06-12 10:00:00"), category: .neutral, secondsSinceInput: 5))
        XCTAssertEqual(next.earnedSecondsToday, 0)
        XCTAssertEqual(next.distractingSecondsToday, 0)
    }

    func testBuildingUnlockEventFires() {
        var s = GameState.initial(dayKey: "2026-06-12")
        s.totalEarnedSeconds = 30 * 60 - 3   // 3s before hut threshold
        s.earnedSecondsToday = 100
        let (next, events) = GameEngine.process(s, tick: Tick(date: date("2026-06-12 10:00:00"), category: .productive, secondsSinceInput: 0))
        XCTAssertEqual(next.unlockedBuildings.count, 1)
        XCTAssertEqual(events, [.buildingUnlocked(Buildings.all[0])])
    }
```

- [ ] **Step 2: Run tests, verify fail**

Run: `swift test` — Expected: FAIL — `Tick` / `GameEngine` not defined.

- [ ] **Step 3: Implement GameEngine accrual**

```swift
// Sources/ADHDKiller/Engine/GameEngine.swift
import Foundation

enum AppCategory: String, Codable { case productive, distracting, neutral }

struct Tick {
    let date: Date
    let category: AppCategory
    let secondsSinceInput: TimeInterval
}

enum GameEvent: Equatable {
    case buildingUnlocked(Building)
    case decayChanged(Int)
    case streakChanged(Int)
    case dayRolledOver
}

enum GameEngine {
    static let tickSeconds: Double = 5
    static let inputRecencyWindow: TimeInterval = 180   // 3 min
    static let halfRateFactor = 0.5
    static let streakMinimumMinutes = 60
    static let decayTriggerMinutes = 30
    static let restoreMinutes = 120
    static let maxDecayStage = 3
    static let dayBoundaryHour = 4                      // 4 AM rollover

    static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let shifted = date.addingTimeInterval(-Double(dayBoundaryHour) * 3600)
        let c = calendar.dateComponents([.year, .month, .day], from: shifted)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }

    static func process(_ state: GameState, tick: Tick, calendar: Calendar = .current) -> (GameState, [GameEvent]) {
        var s = state
        var events: [GameEvent] = []

        rollOverIfNeeded(&s, tick: tick, calendar: calendar, events: &events)

        let buildingsBefore = s.unlockedBuildings.count
        switch tick.category {
        case .productive:
            let rate = tick.secondsSinceInput <= inputRecencyWindow ? 1.0 : halfRateFactor
            s.earnedSecondsToday += tickSeconds * rate
            s.totalEarnedSeconds += tickSeconds * rate
        case .distracting:
            s.distractingSecondsToday += tickSeconds
        case .neutral:
            break
        }

        let after = s.unlockedBuildings
        if after.count > buildingsBefore {
            for b in after[buildingsBefore...] { events.append(.buildingUnlocked(b)) }
        }
        return (s, events)
    }

    private static func rollOverIfNeeded(_ s: inout GameState, tick: Tick, calendar: Calendar, events: inout [GameEvent]) {
        // implemented in Task 4
        _ = (tick, calendar)
        _ = events
    }
}
```

- [ ] **Step 4: Run tests, verify pass**

Run: `swift test` — Expected: PASS (8 tests).

- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "feat: game engine point accrual with input-recency rates"
```

---

### Task 4: GameEngine — rollover, streak, decay

**Files:**
- Modify: `Sources/ADHDKiller/Engine/GameEngine.swift`
- Modify: `Tests/ADHDKillerTests/GameEngineTests.swift`

- [ ] **Step 1: Write failing tests** (append)

```swift
    // MARK: rollover / streak / decay

    /// Build a state that "lived" yesterday with given focus minutes.
    private func stateAfterDay(focusMinutes: Int, dayKey: String = "2026-06-12", streak: Int = 0, decay: Int = 0) -> GameState {
        var s = GameState.initial(dayKey: dayKey)
        s.earnedSecondsToday = Double(focusMinutes * 60)
        s.totalEarnedSeconds = Double(focusMinutes * 60)
        s.streak = streak
        s.decayStage = decay
        return s
    }

    func testDayKeyUses4AMBoundary() {
        XCTAssertEqual(GameEngine.dayKey(for: date("2026-06-13 03:59:00")), "2026-06-12")
        XCTAssertEqual(GameEngine.dayKey(for: date("2026-06-13 04:01:00")), "2026-06-13")
    }

    func testRolloverArchivesDayAndResets() {
        let s = stateAfterDay(focusMinutes: 90)
        let (next, events) = GameEngine.process(s, tick: Tick(date: date("2026-06-13 09:00:00"), category: .neutral, secondsSinceInput: 0))
        XCTAssertEqual(next.currentDayKey, "2026-06-13")
        XCTAssertEqual(next.history, [DayRecord(dayKey: "2026-06-12", focusMinutes: 90)])
        XCTAssertEqual(next.earnedSecondsToday, 0)
        XCTAssertTrue(events.contains(.dayRolledOver))
    }

    func testStreakIncrementsOnGoodDay() {
        let s = stateAfterDay(focusMinutes: 60, streak: 5)
        let (next, events) = GameEngine.process(s, tick: Tick(date: date("2026-06-13 09:00:00"), category: .neutral, secondsSinceInput: 0))
        XCTAssertEqual(next.streak, 6)
        XCTAssertTrue(events.contains(.streakChanged(6)))
    }

    func testStreakResetsOnBadDay() {
        let s = stateAfterDay(focusMinutes: 20, streak: 5)
        let (next, _) = GameEngine.process(s, tick: Tick(date: date("2026-06-13 09:00:00"), category: .neutral, secondsSinceInput: 0))
        XCTAssertEqual(next.streak, 0)
    }

    func testDecayAdvancesOnIdleDayCappedAt3() {
        let s = stateAfterDay(focusMinutes: 10, decay: 3)
        let (next, _) = GameEngine.process(s, tick: Tick(date: date("2026-06-13 09:00:00"), category: .neutral, secondsSinceInput: 0))
        XCTAssertEqual(next.decayStage, 3)
    }

    func testDecayRestoresAfterGoodDay() {
        let s = stateAfterDay(focusMinutes: 120, decay: 2)
        let (next, events) = GameEngine.process(s, tick: Tick(date: date("2026-06-13 09:00:00"), category: .neutral, secondsSinceInput: 0))
        XCTAssertEqual(next.decayStage, 0)
        XCTAssertTrue(events.contains(.decayChanged(0)))
    }

    func testMultiDayGapAddsDecayAndKillsStreak() {
        let s = stateAfterDay(focusMinutes: 120, streak: 9)
        // 4 days later: yesterday was good, but 3 missed days = idle
        let (next, _) = GameEngine.process(s, tick: Tick(date: date("2026-06-16 09:00:00"), category: .neutral, secondsSinceInput: 0))
        XCTAssertEqual(next.streak, 0)
        XCTAssertEqual(next.decayStage, 3)  // 3 idle days, capped
        XCTAssertEqual(next.currentDayKey, "2026-06-16")
        XCTAssertEqual(next.history.count, 1) // only lived days archived
    }
```

- [ ] **Step 2: Run tests, verify fail**

Run: `swift test` — Expected: rollover tests FAIL (stub does nothing).

- [ ] **Step 3: Implement rollover**

Replace the `rollOverIfNeeded` stub:

```swift
    private static func rollOverIfNeeded(_ s: inout GameState, tick: Tick, calendar: Calendar, events: inout [GameEvent]) {
        let newKey = dayKey(for: tick.date, calendar: calendar)
        guard newKey != s.currentDayKey else { return }

        let yesterdayFocus = s.todayFocusMinutes
        s.history.append(DayRecord(dayKey: s.currentDayKey, focusMinutes: yesterdayFocus))

        let missedDays = max(0, gameDaysBetween(s.currentDayKey, newKey, calendar: calendar) - 1)

        // Streak
        let oldStreak = s.streak
        s.streak = (yesterdayFocus >= streakMinimumMinutes && missedDays == 0) ? s.streak + 1 : 0
        if s.streak != oldStreak { events.append(.streakChanged(s.streak)) }

        // Decay
        let oldDecay = s.decayStage
        if yesterdayFocus >= restoreMinutes {
            s.decayStage = 0
        } else if yesterdayFocus < decayTriggerMinutes {
            s.decayStage += 1
        }
        s.decayStage = min(maxDecayStage, s.decayStage + missedDays)
        if s.decayStage != oldDecay { events.append(.decayChanged(s.decayStage)) }

        s.earnedSecondsToday = 0
        s.distractingSecondsToday = 0
        s.currentDayKey = newKey
        events.append(.dayRolledOver)
    }

    private static func gameDaysBetween(_ a: String, _ b: String, calendar: Calendar) -> Int {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = calendar.timeZone
        guard let da = f.date(from: a), let db = f.date(from: b) else { return 1 }
        return calendar.dateComponents([.day], from: da, to: db).day ?? 1
    }
```

Note: `testMultiDayGapAddsDecayAndKillsStreak` expects good-yesterday restore (decay → 0) then +3 missed days capped at 3.

- [ ] **Step 4: Run tests, verify pass**

Run: `swift test` — Expected: PASS (15 tests).

- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "feat: day rollover with streak, gentle decay, multi-day gaps"
```

---

### Task 5: Classifier

**Files:**
- Create: `Sources/ADHDKiller/Tracking/Classifier.swift`
- Create: `Tests/ADHDKillerTests/ClassifierTests.swift`

- [ ] **Step 1: Write failing tests**

```swift
// Tests/ADHDKillerTests/ClassifierTests.swift
import XCTest
@testable import ADHDKiller

final class ClassifierTests: XCTestCase {
    func testDefaultsLoadFromBundle() throws {
        let c = try Classifier.withBundledDefaults()
        XCTAssertEqual(c.category(for: "com.apple.dt.Xcode"), .productive)
        XCTAssertEqual(c.category(for: "com.spotify.client"), .distracting)
    }

    func testUnknownAppIsNeutral() throws {
        let c = try Classifier.withBundledDefaults()
        XCTAssertEqual(c.category(for: "com.example.unknown"), .neutral)
    }

    func testOverrideWinsOverDefault() throws {
        var c = try Classifier.withBundledDefaults()
        c.setOverride("com.spotify.client", category: .productive)
        XCTAssertEqual(c.category(for: "com.spotify.client"), .productive)
    }

    func testOverridesPersistInState() throws {
        var c = try Classifier.withBundledDefaults()
        c.setOverride("com.foo.bar", category: .distracting)
        let restored = try Classifier.withBundledDefaults(overrides: c.overrides)
        XCTAssertEqual(restored.category(for: "com.foo.bar"), .distracting)
    }
}
```

- [ ] **Step 2: Run tests, verify fail**

Run: `swift test` — Expected: FAIL — `Classifier` not defined.

- [ ] **Step 3: Implement Classifier**

```swift
// Sources/ADHDKiller/Tracking/Classifier.swift
import Foundation

struct Classifier {
    private let defaults: [String: AppCategory]
    private(set) var overrides: [String: AppCategory]

    init(defaults: [String: AppCategory], overrides: [String: AppCategory] = [:]) {
        self.defaults = defaults
        self.overrides = overrides
    }

    static func withBundledDefaults(overrides: [String: AppCategory] = [:]) throws -> Classifier {
        struct DefaultsFile: Decodable { let productive: [String]; let distracting: [String] }
        let url = Bundle.module.url(forResource: "default-classifications", withExtension: "json")!
        let file = try JSONDecoder().decode(DefaultsFile.self, from: Data(contentsOf: url))
        var map: [String: AppCategory] = [:]
        for id in file.productive { map[id] = .productive }
        for id in file.distracting { map[id] = .distracting }
        return Classifier(defaults: map, overrides: overrides)
    }

    func category(for bundleID: String) -> AppCategory {
        overrides[bundleID] ?? defaults[bundleID] ?? .neutral
    }

    mutating func setOverride(_ bundleID: String, category: AppCategory) {
        overrides[bundleID] = category
    }
}
```

- [ ] **Step 4: Run tests, verify pass**

Run: `swift test` — Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "feat: app classifier with bundled defaults and user overrides"
```

---

### Task 6: StateStore

**Files:**
- Create: `Sources/ADHDKiller/Storage/StateStore.swift`
- Create: `Tests/ADHDKillerTests/StateStoreTests.swift`

- [ ] **Step 1: Write failing tests**

```swift
// Tests/ADHDKillerTests/StateStoreTests.swift
import XCTest
@testable import ADHDKiller

final class StateStoreTests: XCTestCase {
    private var tmp: URL!

    override func setUp() {
        tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("adhdkiller-tests-\(UUID().uuidString)")
    }
    override func tearDown() { try? FileManager.default.removeItem(at: tmp) }

    func testLoadReturnsNilWhenMissing() {
        let store = StateStore(directory: tmp)
        XCTAssertNil(store.load())
    }

    func testSaveThenLoadRoundTrips() throws {
        let store = StateStore(directory: tmp)
        var persisted = PersistedData(state: .initial(dayKey: "2026-06-12"), overrides: ["a.b": .productive])
        persisted.state.villageName = "Riverwood"
        try store.save(persisted)
        let loaded = store.load()
        XCTAssertEqual(loaded, persisted)
    }

    func testCorruptFileReturnsNil() throws {
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: tmp.appendingPathComponent("state.json"))
        XCTAssertNil(StateStore(directory: tmp).load())
    }
}
```

- [ ] **Step 2: Run tests, verify fail**

Run: `swift test` — Expected: FAIL — `StateStore` / `PersistedData` not defined.

- [ ] **Step 3: Implement StateStore**

```swift
// Sources/ADHDKiller/Storage/StateStore.swift
import Foundation

struct PersistedData: Codable, Equatable {
    var state: GameState
    var overrides: [String: AppCategory]
}

struct StateStore {
    let directory: URL
    private var fileURL: URL { directory.appendingPathComponent("state.json") }

    static var defaultDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ADHDKiller")
    }

    init(directory: URL = StateStore.defaultDirectory) {
        self.directory = directory
    }

    func load() -> PersistedData? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? JSONDecoder().decode(PersistedData.self, from: data)
    }

    func save(_ persisted: PersistedData) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(persisted).write(to: fileURL, options: .atomic)
    }
}
```

- [ ] **Step 4: Run tests, verify pass**

Run: `swift test` — Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "feat: JSON state persistence in Application Support"
```

---

### Task 7: VillageRenderer (pure, tested)

**Files:**
- Create: `Sources/ADHDKiller/UI/VillageRenderer.swift`
- Create: `Tests/ADHDKillerTests/VillageRendererTests.swift`

- [ ] **Step 1: Write failing tests**

```swift
// Tests/ADHDKillerTests/VillageRendererTests.swift
import XCTest
@testable import ADHDKiller

final class VillageRendererTests: XCTestCase {
    private func state(totalMinutes: Int, decay: Int = 0) -> GameState {
        var s = GameState.initial(dayKey: "2026-06-12")
        s.totalEarnedSeconds = Double(totalMinutes * 60)
        s.decayStage = decay
        return s
    }

    func testEmptyVillageShowsTerrainOnly() {
        let grid = VillageRenderer.grid(for: state(totalMinutes: 0), hour: 12)
        XCTAssertEqual(grid.count, 5)                       // 5 rows
        XCTAssertTrue(grid.allSatisfy { $0.count == 5 })    // 5 cols
        let flat = grid.flatMap { $0 }
        XCTAssertFalse(flat.contains("🛖"))
    }

    func testBuildingsAppearInSlotOrder() {
        let grid = VillageRenderer.grid(for: state(totalMinutes: 120), hour: 12)
        let flat = grid.flatMap { $0 }
        XCTAssertTrue(flat.contains("🛖"))
        XCTAssertTrue(flat.contains("🏠"))
        XCTAssertTrue(flat.contains("⛲"))
        XCTAssertFalse(flat.contains("🌬️"))
    }

    func testDecayStage2WiltsFlora() {
        let healthy = VillageRenderer.grid(for: state(totalMinutes: 60), hour: 12).flatMap { $0 }
        let wilted = VillageRenderer.grid(for: state(totalMinutes: 60, decay: 2), hour: 12).flatMap { $0 }
        XCTAssertTrue(healthy.contains("🌷"))
        XCTAssertFalse(wilted.contains("🌷"))
        XCTAssertTrue(wilted.contains("🥀"))
    }

    func testNightShowsMoonDayShowsSun() {
        let day = VillageRenderer.grid(for: state(totalMinutes: 0), hour: 12).flatMap { $0 }
        let night = VillageRenderer.grid(for: state(totalMinutes: 0), hour: 23).flatMap { $0 }
        XCTAssertTrue(day.contains("☀️"))
        XCTAssertTrue(night.contains("🌙"))
    }

    func testSkyPalettePhases() {
        XCTAssertEqual(VillageRenderer.skyPhase(hour: 6), .dawn)
        XCTAssertEqual(VillageRenderer.skyPhase(hour: 12), .day)
        XCTAssertEqual(VillageRenderer.skyPhase(hour: 18), .dusk)
        XCTAssertEqual(VillageRenderer.skyPhase(hour: 23), .night)
    }
}
```

- [ ] **Step 2: Run tests, verify fail**

Run: `swift test` — Expected: FAIL — `VillageRenderer` not defined.

- [ ] **Step 3: Implement VillageRenderer**

```swift
// Sources/ADHDKiller/UI/VillageRenderer.swift
import Foundation

enum SkyPhase: Equatable { case dawn, day, dusk, night }

enum VillageRenderer {
    /// 5×5 grid. Row 0 = sky/mountains, rows 1–3 = land with building slots, row 4 = water.
    /// Building slots fill in this fixed order as buildings unlock (deterministic layout).
    /// Slot coordinates: (row, col)
    static let buildingSlots: [(Int, Int)] = [
        (2, 1), (2, 3), (1, 2), (3, 1), (3, 3),
        (1, 1), (1, 3), (2, 0), (2, 4), (3, 2),
    ]

    static func skyPhase(hour: Int) -> SkyPhase {
        switch hour {
        case 5..<8: return .dawn
        case 8..<17: return .day
        case 17..<20: return .dusk
        default: return .night
        }
    }

    static func grid(for state: GameState, hour: Int) -> [[String]] {
        let celestial = skyPhase(hour: hour) == .night ? "🌙" : "☀️"
        let flower = state.decayStage >= 2 ? "🥀" : "🌷"
        let field = state.decayStage >= 2 ? "🍂" : "🌿"

        var g: [[String]] = [
            ["🏔️", "🏔️", celestial, "☁️", "🏔️"],
            ["🌲", "·", "·", "·", "🌳"],
            ["·", "·", "⬜", "·", "·"],          // ⬜ = village green placeholder
            [flower, "·", field, "·", flower],
            ["〰️", "〰️", "〰️", "〰️", "〰️"],
        ]
        // Empty slots show terrain filler
        let fillers = ["🌲", "🌳", field, "🌳", "🌲", field, "🌲", "🌳", field, "🌲"]
        for (i, slot) in buildingSlots.enumerated() {
            g[slot.0][slot.1] = fillers[i]
        }
        g[2][2] = field  // center placeholder until village grows

        let unlocked = state.unlockedBuildings
        for (i, b) in unlocked.enumerated() where i < buildingSlots.count {
            let slot = buildingSlots[i]
            g[slot.0][slot.1] = b.emoji
        }
        // Villagers appear when healthy and village has houses
        if state.decayStage == 0 && unlocked.count >= 2 {
            g[2][2] = "🧑‍🌾"
        }
        return g
    }
}
```

- [ ] **Step 4: Run tests, verify pass**

Run: `swift test` — Expected: PASS. If slot/filler details fight the assertions, adjust fillers (tests are the contract: flowers at row 3 cols 0/4 wilt at decay ≥ 2; buildings appear in slot order).

- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "feat: deterministic emoji village renderer with decay and day/night"
```

---

### Task 8: AppTracker

**Files:**
- Create: `Sources/ADHDKiller/Tracking/AppTracker.swift`

No unit tests — thin macOS API wrapper, verified manually in Task 10.

- [ ] **Step 1: Implement AppTracker**

```swift
// Sources/ADHDKiller/Tracking/AppTracker.swift
import AppKit
import CoreGraphics

struct FrontmostSnapshot {
    let bundleID: String?
    let appName: String?
    let secondsSinceInput: TimeInterval
}

enum AppTracker {
    /// Seconds since last user input across common event types. Permission-free.
    static func secondsSinceLastInput() -> TimeInterval {
        let types: [CGEventType] = [.keyDown, .mouseMoved, .leftMouseDown,
                                    .rightMouseDown, .scrollWheel]
        return types.map {
            CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: $0)
        }.min() ?? 0
    }

    static func snapshot() -> FrontmostSnapshot {
        let app = NSWorkspace.shared.frontmostApplication
        return FrontmostSnapshot(
            bundleID: app?.bundleIdentifier,
            appName: app?.localizedName,
            secondsSinceInput: secondsSinceLastInput()
        )
    }
}
```

- [ ] **Step 2: Verify build**

Run: `swift build` — Expected: success.

- [ ] **Step 3: Commit**

```bash
git add -A && git commit -m "feat: frontmost app and idle-time tracker"
```

---

### Task 9: AppController (glue)

**Files:**
- Create: `Sources/ADHDKiller/AppController.swift`

Glue layer — engine logic already tested; controller verified manually in Task 10.

- [ ] **Step 1: Implement AppController**

```swift
// Sources/ADHDKiller/AppController.swift
import Foundation
import Observation

@Observable
final class AppController {
    var state: GameState
    var currentAppName: String = "—"
    var currentBundleID: String?
    var currentCategory: AppCategory = .neutral
    var isEarning: Bool = false
    var celebration: Building?          // set briefly when a building unlocks

    private(set) var classifier: Classifier
    private let store: StateStore
    private var timer: Timer?
    private var ticksSinceSave = 0

    init(store: StateStore = StateStore()) {
        self.store = store
        let persisted = store.load()
        self.state = persisted?.state ?? .initial(dayKey: GameEngine.dayKey(for: Date()))
        self.classifier = (try? Classifier.withBundledDefaults(overrides: persisted?.overrides ?? [:]))
            ?? Classifier(defaults: [:])
    }

    func start() {
        timer = Timer.scheduledTimer(withTimeInterval: GameEngine.tickSeconds, repeats: true) { [weak self] _ in
            self?.tick(now: Date())
        }
        timer?.tolerance = 1
    }

    func tick(now: Date) {
        let snap = AppTracker.snapshot()
        currentAppName = snap.appName ?? "—"
        currentBundleID = snap.bundleID
        currentCategory = snap.bundleID.map { classifier.category(for: $0) } ?? .neutral

        let tick = Tick(date: now, category: currentCategory, secondsSinceInput: snap.secondsSinceInput)
        let (next, events) = GameEngine.process(state, tick: tick)
        state = next
        isEarning = currentCategory == .productive
            && snap.secondsSinceInput <= GameEngine.inputRecencyWindow

        for event in events {
            if case .buildingUnlocked(let b) = event {
                celebration = b
                DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in
                    if self?.celebration == b { self?.celebration = nil }
                }
            }
        }

        ticksSinceSave += 1
        if ticksSinceSave >= 12 || !events.isEmpty {   // every 60s or on any event
            save()
            ticksSinceSave = 0
        }
    }

    func classifyCurrentApp(as category: AppCategory) {
        guard let id = currentBundleID else { return }
        classifier.setOverride(id, category: category)
        save()
    }

    func setVillageName(_ name: String) {
        state.villageName = name
        save()
    }

    func save() {
        try? store.save(PersistedData(state: state, overrides: classifier.overrides))
    }
}
```

- [ ] **Step 2: Verify build**

Run: `swift build && swift test` — Expected: build + all tests pass.

- [ ] **Step 3: Commit**

```bash
git add -A && git commit -m "feat: app controller wiring tracker, engine, and persistence"
```

---

### Task 10: Popover UI — layout (static first)

**Files:**
- Create: `Sources/ADHDKiller/UI/VillageView.swift`
- Create: `Sources/ADHDKiller/UI/PopoverView.swift`
- Create: `Sources/ADHDKiller/UI/OnboardingView.swift`
- Create: `Sources/ADHDKiller/UI/HistoryView.swift`
- Modify: `Sources/ADHDKiller/ADHDKillerApp.swift`

- [ ] **Step 1: VillageView (static grid; animations in Task 11)**

```swift
// Sources/ADHDKiller/UI/VillageView.swift
import SwiftUI

struct VillageView: View {
    let state: GameState
    var hour: Int = Calendar.current.component(.hour, from: Date())

    var skyGradient: LinearGradient {
        let colors: [Color]
        switch VillageRenderer.skyPhase(hour: hour) {
        case .dawn:  colors = [Color(red: 0.35, green: 0.25, blue: 0.45), Color(red: 0.95, green: 0.6, blue: 0.4)]
        case .day:   colors = [Color(red: 0.25, green: 0.55, blue: 0.85), Color(red: 0.55, green: 0.78, blue: 0.95)]
        case .dusk:  colors = [Color(red: 0.25, green: 0.15, blue: 0.4), Color(red: 0.9, green: 0.45, blue: 0.3)]
        case .night: colors = [Color(red: 0.05, green: 0.07, blue: 0.18), Color(red: 0.12, green: 0.2, blue: 0.32)]
        }
        return LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)
    }

    var body: some View {
        let grid = VillageRenderer.grid(for: state, hour: hour)
        VStack(spacing: 6) {
            ForEach(Array(grid.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 10) {
                    ForEach(Array(row.enumerated()), id: \.offset) { _, cell in
                        Text(cell == "·" ? " " : cell)
                            .font(.system(size: 22))
                            .frame(width: 30, height: 28)
                    }
                }
            }
        }
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity)
        .background(skyGradient)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .saturation(state.decayStage >= 3 ? 0.4 : 1.0)
    }
}
```

- [ ] **Step 2: PopoverView**

```swift
// Sources/ADHDKiller/UI/PopoverView.swift
import SwiftUI

struct PopoverView: View {
    @Bindable var controller: AppController
    @State private var showHistory = false

    var body: some View {
        Group {
            if controller.state.villageName == nil {
                OnboardingView(controller: controller)
            } else if showHistory {
                HistoryView(state: controller.state, back: { showHistory = false })
            } else {
                mainView
            }
        }
        .frame(width: 320)
        .padding(14)
    }

    private var mainView: some View {
        VStack(spacing: 12) {
            header
            ZStack {
                VillageView(state: controller.state)
                if let building = controller.celebration {
                    CelebrationOverlay(building: building)
                }
            }
            statusPill
            progressSection
            footer
        }
    }

    private var header: some View {
        HStack {
            Text("\(controller.state.villageName ?? "") ").font(.headline)
            Spacer()
            Text("Day \(controller.state.dayNumber)").foregroundStyle(.secondary).font(.caption)
            Text("🔥 \(controller.state.streak)").font(.caption)
        }
    }

    private var statusPill: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(controller.isEarning ? Color.green : Color.gray)
                .frame(width: 8, height: 8)
            Text(controller.isEarning ? "Focused — \(controller.currentAppName)" : controller.currentAppName)
                .font(.caption)
            Spacer()
            Text("\(controller.state.todayFocusMinutes) min today").font(.caption).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
    }

    private var progressSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let next = controller.state.nextBuilding {
                let progress = min(1.0, Double(controller.state.totalFocusMinutes) / Double(next.thresholdMinutes))
                ProgressView(value: progress)
                    .tint(.green)
                Text("🏗️ Next: \(next.emoji) \(next.name) at \(formatMinutes(next.thresholdMinutes)) total focus")
                    .font(.caption2).foregroundStyle(.secondary)
            } else {
                Text("🏰 Village complete — legend status").font(.caption2)
            }
        }
    }

    private var footer: some View {
        HStack {
            Menu("🏷️ \(controller.currentAppName)") {
                Text("Classify current app").font(.caption)
                Button("✅ Productive") { controller.classifyCurrentApp(as: .productive) }
                Button("❌ Distracting") { controller.classifyCurrentApp(as: .distracting) }
                Button("➖ Neutral") { controller.classifyCurrentApp(as: .neutral) }
            }
            .menuStyle(.borderlessButton).fixedSize()
            Spacer()
            Button("📊") { showHistory = true }.buttonStyle(.plain)
            Button("Quit") { NSApplication.shared.terminate(nil) }
                .buttonStyle(.plain).foregroundStyle(.secondary)
        }
        .font(.caption)
    }

    private func formatMinutes(_ m: Int) -> String {
        m < 60 ? "\(m)m" : (m % 60 == 0 ? "\(m / 60)h" : "\(m / 60)h \(m % 60)m")
    }
}

struct CelebrationOverlay: View {
    let building: Building
    var body: some View {
        VStack(spacing: 6) {
            Text(building.emoji).font(.system(size: 44))
            Text("\(building.name) built!").font(.headline)
        }
        .padding(20)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
    }
}
```

- [ ] **Step 3: OnboardingView + HistoryView**

```swift
// Sources/ADHDKiller/UI/OnboardingView.swift
import SwiftUI

struct OnboardingView: View {
    @Bindable var controller: AppController
    @State private var name = ""

    var body: some View {
        VStack(spacing: 14) {
            Text("🏕️").font(.system(size: 40))
            Text("Found your village").font(.headline)
            Text("It grows when you focus. Name it:")
                .font(.caption).foregroundStyle(.secondary)
            TextField("Village name", text: $name)
                .textFieldStyle(.roundedBorder)
                .onSubmit(found)
            Button("Found Village", action: found)
                .buttonStyle(.borderedProminent)
                .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding(.vertical, 10)
    }

    private func found() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        controller.setVillageName(trimmed)
    }
}
```

```swift
// Sources/ADHDKiller/UI/HistoryView.swift
import SwiftUI

struct HistoryView: View {
    let state: GameState
    let back: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Button("← Back", action: back).buttonStyle(.plain).font(.caption)
                Spacer()
                Text("History").font(.headline)
                Spacer()
            }
            if state.history.isEmpty {
                Text("No days recorded yet.").font(.caption).foregroundStyle(.secondary)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(state.history.suffix(30).reversed(), id: \.dayKey) { day in
                            HStack {
                                Text(day.dayKey).font(.caption.monospaced())
                                Spacer()
                                Text("\(day.focusMinutes) min")
                                    .font(.caption)
                                    .foregroundStyle(day.focusMinutes >= 60 ? .green : .secondary)
                            }
                        }
                    }
                }
                .frame(maxHeight: 200)
            }
            HStack {
                Text("Total: \(state.totalFocusMinutes / 60)h \(state.totalFocusMinutes % 60)m lifetime focus")
                    .font(.caption2).foregroundStyle(.secondary)
                Spacer()
            }
        }
        .padding(.vertical, 6)
    }
}
```

- [ ] **Step 4: Wire into app entry**

Replace `ADHDKillerApp.swift` body:

```swift
// Sources/ADHDKiller/ADHDKillerApp.swift
import SwiftUI

@main
struct ADHDKillerApp: App {
    @State private var controller: AppController

    init() {
        NSApplication.shared.setActivationPolicy(.accessory)
        let c = AppController()
        c.start()
        _controller = State(initialValue: c)
    }

    var body: some Scene {
        MenuBarExtra {
            PopoverView(controller: controller)
        } label: {
            // Icon reflects village health: wilted variant during decay (spec §5)
            Text(controller.state.decayStage >= 2
                 ? "🥀\(controller.state.unlockedBuildings.count)"
                 : "🌲\(controller.state.unlockedBuildings.count)")
        }
        .menuBarExtraStyle(.window)
    }
}
```

- [ ] **Step 5: Build, run, verify manually**

Run: `swift build && swift test` — Expected: pass.
Run: `swift run ADHDKiller` — Expected: 🌲0 appears in menu bar; click → onboarding naming view; name village → main popover with village grid, status pill (green dot while typing in terminal if terminal classified productive), progress bar. Quit button works.

- [ ] **Step 6: Commit**

```bash
git add -A && git commit -m "feat: menu bar popover UI with onboarding and history"
```

---

### Task 11: Animations

**Files:**
- Modify: `Sources/ADHDKiller/UI/VillageView.swift`
- Modify: `Sources/ADHDKiller/UI/PopoverView.swift`

All animations respect `accessibilityReduceMotion`.

- [ ] **Step 1: Ambient village animations**

Replace `VillageView.swift`:

```swift
// Sources/ADHDKiller/UI/VillageView.swift
import SwiftUI

struct VillageView: View {
    let state: GameState
    var hour: Int = Calendar.current.component(.hour, from: Date())
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var skyGradient: LinearGradient {
        let colors: [Color]
        switch VillageRenderer.skyPhase(hour: hour) {
        case .dawn:  colors = [Color(red: 0.35, green: 0.25, blue: 0.45), Color(red: 0.95, green: 0.6, blue: 0.4)]
        case .day:   colors = [Color(red: 0.25, green: 0.55, blue: 0.85), Color(red: 0.55, green: 0.78, blue: 0.95)]
        case .dusk:  colors = [Color(red: 0.25, green: 0.15, blue: 0.4), Color(red: 0.9, green: 0.45, blue: 0.3)]
        case .night: colors = [Color(red: 0.05, green: 0.07, blue: 0.18), Color(red: 0.12, green: 0.2, blue: 0.32)]
        }
        return LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)
    }

    var body: some View {
        Group {
            if reduceMotion {
                staticGrid(time: 0)
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 20)) { ctx in
                    staticGrid(time: ctx.date.timeIntervalSinceReferenceDate)
                }
            }
        }
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity)
        .background(skyGradient)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .saturation(state.decayStage >= 3 ? 0.4 : 1.0)
        .animation(.easeInOut(duration: 1.5), value: state.decayStage)
    }

    private func staticGrid(time: TimeInterval) -> some View {
        let grid = VillageRenderer.grid(for: state, hour: hour)
        return VStack(spacing: 6) {
            ForEach(Array(grid.enumerated()), id: \.offset) { rowIdx, row in
                HStack(spacing: 10) {
                    ForEach(Array(row.enumerated()), id: \.offset) { colIdx, cell in
                        cellView(cell, row: rowIdx, col: colIdx, time: time)
                            .frame(width: 30, height: 28)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func cellView(_ cell: String, row: Int, col: Int, time: TimeInterval) -> some View {
        let text = Text(cell == "·" ? " " : cell).font(.system(size: 22))
        switch cell {
        case "☁️":
            // Clouds drift slowly back and forth across their cell
            text.offset(x: sin(time / 9 + Double(col)) * 7)
        case "〰️":
            // Water shimmer: gentle phase-offset bob per column
            text.offset(x: sin(time / 1.6 + Double(col) * 1.2) * 2)
                .opacity(0.8 + 0.2 * sin(time / 2 + Double(col)))
        case "☀️", "🌙":
            text.offset(y: sin(time / 6) * 2)
        case "🧑‍🌾":
            // Villager wanders a little
            text.offset(x: sin(time / 4) * 5)
        default:
            // New buildings get a spring pop-in via transition in parent ZStack
            text
        }
    }
}
```

- [ ] **Step 2: Celebration + stagger + pulse in PopoverView**

Apply these modifications to `PopoverView.swift`:

Replace `CelebrationOverlay` with animated version:

```swift
struct CelebrationOverlay: View {
    let building: Building
    @State private var appeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if !reduceMotion {
                ForEach(0..<12, id: \.self) { i in
                    ConfettiParticle(index: i, fired: appeared)
                }
            }
            VStack(spacing: 6) {
                Text(building.emoji).font(.system(size: 44))
                    .scaleEffect(appeared ? 1 : 0.2)
                Text("\(building.name) built!").font(.headline)
            }
            .padding(20)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
            .scaleEffect(appeared ? 1 : 0.7)
            .opacity(appeared ? 1 : 0)
        }
        .onAppear {
            withAnimation(reduceMotion ? .none : .spring(response: 0.45, dampingFraction: 0.55)) {
                appeared = true
            }
        }
    }
}

struct ConfettiParticle: View {
    let index: Int
    let fired: Bool
    private static let emojis = ["🎉", "✨", "⭐️", "🎊"]

    var body: some View {
        let angle = Double(index) / 12 * 2 * .pi
        Text(Self.emojis[index % Self.emojis.count])
            .font(.system(size: 14))
            .offset(x: fired ? cos(angle) * 90 : 0,
                    y: fired ? sin(angle) * 70 : 0)
            .opacity(fired ? 0 : 1)
            .animation(.easeOut(duration: 1.2).delay(Double(index) * 0.03), value: fired)
    }
}
```

In `mainView`, add staggered entrance and animate celebration insertion — replace `mainView` with:

```swift
    @State private var entered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var mainView: some View {
        VStack(spacing: 12) {
            header
                .opacity(entered ? 1 : 0).offset(y: entered ? 0 : -6)
            ZStack {
                VillageView(state: controller.state)
                if let building = controller.celebration {
                    CelebrationOverlay(building: building)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .animation(.spring(response: 0.4, dampingFraction: 0.7), value: controller.celebration)
            .opacity(entered ? 1 : 0).scaleEffect(entered ? 1 : 0.97)
            statusPill
                .opacity(entered ? 1 : 0).offset(y: entered ? 0 : 6)
            progressSection
                .opacity(entered ? 1 : 0).offset(y: entered ? 0 : 6)
            footer
                .opacity(entered ? 1 : 0)
        }
        .onAppear {
            entered = reduceMotion
            guard !reduceMotion else { return }
            withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { entered = true }
        }
        .onDisappear { entered = reduceMotion }
    }
```

In `statusPill`, make the dot breathe — replace the `Circle()` line with:

```swift
            BreathingDot(earning: controller.isEarning)
```

and add:

```swift
struct BreathingDot: View {
    let earning: Bool
    @State private var pulse = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Circle()
            .fill(earning ? Color.green : Color.gray)
            .frame(width: 8, height: 8)
            .scaleEffect(pulse && earning ? 1.35 : 1.0)
            .opacity(pulse && earning ? 0.7 : 1.0)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) {
                    pulse = true
                }
            }
    }
}
```

In `header`, make streak flame scale with streak length — replace the streak `Text` with:

```swift
            Text("🔥 \(controller.state.streak)")
                .font(.caption)
                .scaleEffect(1.0 + min(0.3, Double(controller.state.streak) * 0.02))
```

In `progressSection`, animate progress changes — add below `.tint(.green)`:

```swift
                    .animation(.easeOut(duration: 0.8), value: progress)
```

- [ ] **Step 3: Build, run, verify manually**

Run: `swift build && swift test` — Expected: pass.
Run: `swift run ADHDKiller` — Expected: popover content staggers in; clouds drift; water shimmers; status dot pulses green while typing in a productive app. To verify celebration: temporarily edit `state.json` (`totalEarnedSeconds` to `1795`), relaunch, focus a productive app for ~10s → hut celebration with confetti.

- [ ] **Step 4: Commit**

```bash
git add -A && git commit -m "feat: ambient animations, celebration overlay, staggered popover"
```

---

### Task 12: README, LICENSE, open source polish

**Files:**
- Create: `LICENSE` (MIT)
- Create: `README.md`
- Modify: `.gitignore`

- [ ] **Step 1: MIT LICENSE**

Standard MIT text, copyright 2026 Dewansh Shukla.

- [ ] **Step 2: README.md**

Cover: what it is (1 paragraph + screenshot placeholder), how it works (mechanics table: points, buildings, decay, streak), privacy statement (all local, no network, no input content captured, permission-free), install (`swift build -c release`), contributing (defaults list `Sources/ADHDKiller/Resources/default-classifications.json` welcomes PRs), license.

- [ ] **Step 3: Update .gitignore**

```
.superpowers/
.DS_Store
.build/
*.xcodeproj
```

- [ ] **Step 4: Final verification**

Run: `swift build -c release && swift test`
Expected: clean release build, all tests pass.

- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "docs: README, MIT license, gitignore"
```

---

### Task 13: Manual end-to-end acceptance

- [ ] **Step 1: Fresh-state run**

```bash
rm -rf ~/Library/Application\ Support/ADHDKiller
swift run ADHDKiller
```

Checklist:
1. Menu bar shows 🌲0, no Dock icon.
2. Click → onboarding; name village → main view.
3. Work in productive app 2–3 min → "min today" increments, dot pulses green.
4. Switch to distracting app → dot gray, no increment.
5. Leave machine untouched 4 min in productive app → earning stops (dot gray).
6. Classify menu: mark current app productive → dot turns green within 5s.
7. Quit and relaunch → state restored (name, minutes, day number).
8. History view shows correctly after first rollover (or seed `history` in state.json).

- [ ] **Step 2: Fix anything broken, commit fixes**

```bash
git add -A && git commit -m "fix: end-to-end acceptance fixes"
```
