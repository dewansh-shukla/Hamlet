import XCTest
@testable import Hamlet

final class ScenePlanTests: XCTestCase {
    private func state(totalMinutes: Int, decay: Int = 0) -> GameState {
        var s = GameState.initial(dayKey: "2026-06-12")
        s.totalEarnedSeconds = Double(totalMinutes * 60)
        s.decayStage = decay
        return s
    }

    func testPlacementsAreDeterministicPrefixOfSlots() {
        let plan = ScenePlan.make(state: state(totalMinutes: 120))   // 3 buildings
        XCTAssertEqual(plan.placements.count, 3)
        XCTAssertEqual(plan.placements.map(\.building.name), ["Hut", "House", "Well"])
        XCTAssertEqual(plan.placements.map(\.position), Array(ScenePlan.slots.prefix(3)))
        XCTAssertEqual(plan, ScenePlan.make(state: state(totalMinutes: 120)))   // deterministic
    }

    func testVillagerCountIsHalfBuildingCount() {
        XCTAssertEqual(ScenePlan.make(state: state(totalMinutes: 0)).villagerCount, 0)
        XCTAssertEqual(ScenePlan.make(state: state(totalMinutes: 60)).villagerCount, 1)   // 2 bldgs
        XCTAssertEqual(ScenePlan.make(state: state(totalMinutes: 300)).villagerCount, 2)  // 5 bldgs
    }

    func testFlagsFollowDecay() {
        let healthy = ScenePlan.make(state: state(totalMinutes: 60, decay: 0))
        XCTAssertTrue(healthy.showSmoke); XCTAssertFalse(healthy.showLeaves)
        XCTAssertEqual(healthy.desaturation, 0)

        let bad = ScenePlan.make(state: state(totalMinutes: 60, decay: 3))
        XCTAssertFalse(bad.showSmoke); XCTAssertTrue(bad.showLeaves)
        XCTAssertEqual(bad.desaturation, 0.6, accuracy: 0.001)

        let empty = ScenePlan.make(state: state(totalMinutes: 0, decay: 0))
        XCTAssertFalse(empty.showSmoke)   // no buildings, no chimneys
    }
}
