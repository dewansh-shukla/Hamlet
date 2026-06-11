// Tests/HamletTests/UsageLogTests.swift
import XCTest
@testable import Hamlet

final class UsageLogTests: XCTestCase {
    func testGameStateRoundTripsWithUsage() throws {
        var s = GameState.initial(dayKey: "2026-06-12")
        s.usage.daily["2026-06-12"] = ["com.a.b": 300]
        s.usage.appNames["com.a.b"] = "AppB"
        s.usage.lifetime["com.a.b"] = 4500
        let back = try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(s))
        XCTAssertEqual(back, s)
    }

    func testV1StateFileDecodesWithEmptyUsage() throws {
        // Exact shape a v1 Hamlet wrote (no usage key anywhere).
        let v1 = """
        {"state":{"villageName":"Riverwood","totalEarnedSeconds":3600,
        "earnedSecondsToday":600,"distractingSecondsToday":0,"streak":2,
        "decayStage":0,"currentDayKey":"2026-06-12",
        "history":[{"dayKey":"2026-06-11","focusMinutes":75}]},
        "overrides":{"com.x.y":"productive"}}
        """
        let data = try XCTUnwrap(v1.data(using: .utf8))
        let persisted = try JSONDecoder().decode(PersistedData.self, from: data)
        XCTAssertEqual(persisted.state.villageName, "Riverwood")
        XCTAssertEqual(persisted.state.usage, UsageLog())
        XCTAssertEqual(persisted.overrides["com.x.y"], .productive)
    }

    func testSecondsOnDaySortedDescending() {
        var log = UsageLog()
        log.daily["2026-06-12"] = ["a": 10, "b": 99, "c": 50]
        XCTAssertEqual(log.seconds(on: "2026-06-12").map(\.bundleID), ["b", "c", "a"])
        XCTAssertTrue(log.seconds(on: "2026-01-01").isEmpty)
    }

    func testDayTotalsUseCurrentClassification() {
        var log = UsageLog()
        log.daily["2026-06-12"] = ["prod.app": 100, "bad.app": 40, "meh.app": 7]
        var c = Classifier(defaults: ["prod.app": .productive, "bad.app": .distracting])
        let t1 = log.dayTotals(on: "2026-06-12", classifier: c)
        XCTAssertEqual(t1.focus, 100); XCTAssertEqual(t1.distracting, 40); XCTAssertEqual(t1.neutral, 7)
        c.setOverride("bad.app", category: .productive)   // retroactive reclassification
        let t2 = log.dayTotals(on: "2026-06-12", classifier: c)
        XCTAssertEqual(t2.focus, 140); XCTAssertEqual(t2.distracting, 0)
    }
}
