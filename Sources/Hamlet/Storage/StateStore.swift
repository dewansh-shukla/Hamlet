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
            .appendingPathComponent("Hamlet")
    }

    init(directory: URL = StateStore.defaultDirectory) {
        self.directory = directory
    }

    func load() -> PersistedData? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        guard let decoded = try? JSONDecoder().decode(PersistedData.self, from: data) else {
            // Don't silently destroy a village: keep the unreadable file for recovery.
            try? FileManager.default.copyItem(at: fileURL, to: directory.appendingPathComponent("state.json.bak"))
            return nil
        }
        return decoded
    }

    func save(_ persisted: PersistedData) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(persisted).write(to: fileURL, options: .atomic)
    }
}
