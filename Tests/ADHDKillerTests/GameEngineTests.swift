// Tests/ADHDKillerTests/GameEngineTests.swift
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
}
