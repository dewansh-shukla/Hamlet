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
