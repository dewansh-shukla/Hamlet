// Tests/HamletTests/GameEngineTests.swift
import XCTest
@testable import Hamlet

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

    // MARK: rollover / streak / decay

    /// Build a state that "lived" yesterday with given focus minutes.
    private func stateAfterDay(focusMinutes: Int, distractingMinutes: Int = 0, dayKey: String = "2026-06-12", streak: Int = 0, decay: Int = 0) -> GameState {
        var s = GameState.initial(dayKey: dayKey)
        s.earnedSecondsToday = Double(focusMinutes * 60)
        s.totalEarnedSeconds = Double(focusMinutes * 60)
        s.distractingSecondsToday = Double(distractingMinutes * 60)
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

    func testDistractingDominatedDayAdvancesDecay() {
        let s = stateAfterDay(focusMinutes: 45, distractingMinutes: 120)
        let (next, _) = GameEngine.process(s, tick: Tick(date: date("2026-06-13 09:00:00"), category: .neutral, secondsSinceInput: 0))
        XCTAssertEqual(next.decayStage, 1)
    }

    func testBalancedDayDoesNotAdvanceDecay() {
        let s = stateAfterDay(focusMinutes: 45, distractingMinutes: 30)
        let (next, _) = GameEngine.process(s, tick: Tick(date: date("2026-06-13 09:00:00"), category: .neutral, secondsSinceInput: 0))
        XCTAssertEqual(next.decayStage, 0)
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

    // MARK: usage tracking

    func testTickRecordsUsageForAllCategories() {
        let s = GameState.initial(dayKey: "2026-06-12")
        let t = Tick(date: date("2026-06-12 10:00:00"), category: .neutral,
                     secondsSinceInput: 0, bundleID: "com.some.app", appName: "SomeApp")
        let (next, _) = GameEngine.process(s, tick: t)
        XCTAssertEqual(next.usage.daily["2026-06-12"]?["com.some.app"], 5)
        XCTAssertEqual(next.usage.lifetime["com.some.app"], 5)
        XCTAssertEqual(next.usage.appNames["com.some.app"], "SomeApp")
    }

    func testTickWithoutBundleIDRecordsNothing() {
        let s = GameState.initial(dayKey: "2026-06-12")
        let t = Tick(date: date("2026-06-12 10:00:00"), category: .productive, secondsSinceInput: 0)
        let (next, _) = GameEngine.process(s, tick: t)
        XCTAssertTrue(next.usage.daily.isEmpty)
        XCTAssertTrue(next.usage.lifetime.isEmpty)
    }

    func testUsageAccumulatesAcrossTicks() {
        var s = GameState.initial(dayKey: "2026-06-12")
        let t = Tick(date: date("2026-06-12 10:00:00"), category: .productive,
                     secondsSinceInput: 0, bundleID: "a.b", appName: "AB")
        (s, _) = GameEngine.process(s, tick: t)
        (s, _) = GameEngine.process(s, tick: t)
        XCTAssertEqual(s.usage.daily["2026-06-12"]?["a.b"], 10)
        XCTAssertEqual(s.usage.lifetime["a.b"], 10)
    }

    func testRolloverPrunesDailyUsageBeyondRetention() {
        var s = GameState.initial(dayKey: "2026-06-12")
        s.usage.daily["2026-01-01"] = ["old.app": 100]   // 163 game-days before 2026-06-13
        s.usage.daily["2026-06-12"] = ["new.app": 100]
        s.usage.lifetime = ["old.app": 100, "new.app": 100]
        let (next, _) = GameEngine.process(
            s, tick: Tick(date: date("2026-06-13 09:00:00"), category: .neutral, secondsSinceInput: 0))
        XCTAssertNil(next.usage.daily["2026-01-01"])          // pruned
        XCTAssertNotNil(next.usage.daily["2026-06-12"])       // kept
        XCTAssertEqual(next.usage.lifetime["old.app"], 100)   // lifetime never pruned
    }
}
