// Tests/HamletTests/VillageRendererTests.swift
import XCTest
@testable import Hamlet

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

    func testSmokeRisesWhenHealthyWithBuildings() {
        let healthy = VillageRenderer.grid(for: state(totalMinutes: 60), hour: 12).flatMap { $0 }
        XCTAssertTrue(healthy.contains("💨"))
    }

    func testNoSmokeWhenDecayedOrEmpty() {
        let decayed = VillageRenderer.grid(for: state(totalMinutes: 60, decay: 1), hour: 12).flatMap { $0 }
        let empty = VillageRenderer.grid(for: state(totalMinutes: 0), hour: 12).flatMap { $0 }
        XCTAssertFalse(decayed.contains("💨"))
        XCTAssertFalse(empty.contains("💨"))
    }
}
