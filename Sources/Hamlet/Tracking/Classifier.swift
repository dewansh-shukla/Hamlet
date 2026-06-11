// Sources/Hamlet/Tracking/Classifier.swift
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
        guard let url = Bundle.module.url(forResource: "default-classifications", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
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
