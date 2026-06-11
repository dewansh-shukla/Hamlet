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
}
