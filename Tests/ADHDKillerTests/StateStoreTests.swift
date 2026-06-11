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
