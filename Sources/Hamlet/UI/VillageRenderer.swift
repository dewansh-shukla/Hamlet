// Sources/Hamlet/UI/VillageRenderer.swift
import Foundation

enum SkyPhase: Equatable { case dawn, day, dusk, night }

enum VillageRenderer {
    /// 5×5 grid. Row 0 = sky/mountains, rows 1–3 = land with building slots, row 4 = water.
    /// Building slots fill in this fixed order as buildings unlock (deterministic layout).
    /// Slot coordinates: (row, col)
    static let buildingSlots: [(Int, Int)] = [
        (2, 1), (2, 3), (1, 2), (3, 1), (3, 3),
        (1, 1), (1, 3), (2, 0), (2, 4), (3, 2),
    ]

    static func skyPhase(hour: Int) -> SkyPhase {
        switch hour {
        case 5..<8: return .dawn
        case 8..<17: return .day
        case 17..<20: return .dusk
        default: return .night
        }
    }

    static func grid(for state: GameState, hour: Int) -> [[String]] {
        let celestial = skyPhase(hour: hour) == .night ? "🌙" : "☀️"
        let flower = state.decayStage >= 2 ? "🥀" : "🌷"
        let field = state.decayStage >= 2 ? "🍂" : "🌿"

        var g: [[String]] = [
            ["🏔️", "🏔️", celestial, "☁️", "🏔️"],
            ["🌲", "·", "·", "·", "🌳"],
            ["·", "·", "·", "·", "·"],
            [flower, "·", "·", "·", flower],
            ["〰️", "〰️", "〰️", "〰️", "〰️"],
        ]
        // Empty slots show terrain filler
        let fillers = ["🌲", "🌳", field, "🌳", "🌲", field, "🌲", "🌳", field, "🌲"]
        for (i, slot) in buildingSlots.enumerated() {
            g[slot.0][slot.1] = fillers[i]
        }
        g[2][2] = field  // center placeholder until village grows

        let unlocked = state.unlockedBuildings
        for (i, b) in unlocked.enumerated() where i < buildingSlots.count {
            let slot = buildingSlots[i]
            g[slot.0][slot.1] = b.emoji
        }
        // Villagers appear when healthy and village has houses
        if state.decayStage == 0 && unlocked.count >= 2 {
            g[2][2] = "🧑‍🌾"
        }
        // Chimney smoke rises above a healthy, populated village
        if state.decayStage == 0 && !unlocked.isEmpty {
            g[0][1] = "💨"
        }
        return g
    }
}
