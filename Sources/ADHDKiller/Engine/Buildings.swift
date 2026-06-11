// Sources/ADHDKiller/Engine/Buildings.swift
struct Building: Codable, Equatable, Identifiable {
    let name: String
    let emoji: String
    let thresholdMinutes: Int   // cumulative lifetime focus minutes
    var id: String { name }
}

enum Buildings {
    /// Ordered by threshold. Unlocked set is always a prefix of this list.
    static let all: [Building] = [
        Building(name: "Hut",      emoji: "🛖", thresholdMinutes: 30),
        Building(name: "House",    emoji: "🏠", thresholdMinutes: 60),
        Building(name: "Well",     emoji: "⛲", thresholdMinutes: 120),
        Building(name: "Windmill", emoji: "🌬️", thresholdMinutes: 180),
        Building(name: "Farm",     emoji: "🌾", thresholdMinutes: 300),
        Building(name: "Market",   emoji: "🏪", thresholdMinutes: 480),
        Building(name: "Church",   emoji: "⛪", thresholdMinutes: 720),
        Building(name: "Tower",    emoji: "🗼", thresholdMinutes: 1080),
        Building(name: "Harbor",   emoji: "⛵", thresholdMinutes: 1440),
        Building(name: "Castle",   emoji: "🏰", thresholdMinutes: 2160),
    ]
}
