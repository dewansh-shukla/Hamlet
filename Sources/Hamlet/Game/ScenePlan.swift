import Foundation

/// Pure description of what the SpriteKit scene should show for a GameState.
/// All layout decisions live here so they can be unit tested; VillageScene
/// just renders the plan.
struct ScenePlan: Equatable {
    struct Placement: Equatable {
        let building: Building
        let position: CGPoint
    }

    let placements: [Placement]
    let villagerCount: Int
    let showSmoke: Bool
    let showLeaves: Bool
    let desaturation: Double   // 0.0 healthy … 0.6 at decay stage 3

    static let sceneSize = CGSize(width: 1000, height: 700)

    /// Fixed organic scatter, one slot per building in unlock order.
    /// Land band is y ≈ 200…450 (water below, tree line above).
    static let slots: [CGPoint] = [
        CGPoint(x: 380, y: 330), CGPoint(x: 620, y: 300), CGPoint(x: 500, y: 410),
        CGPoint(x: 260, y: 380), CGPoint(x: 740, y: 390), CGPoint(x: 320, y: 250),
        CGPoint(x: 680, y: 220), CGPoint(x: 160, y: 300), CGPoint(x: 850, y: 310),
        CGPoint(x: 500, y: 240),
    ]

    static func make(state: GameState) -> ScenePlan {
        let unlocked = state.unlockedBuildings
        let placements = zip(unlocked, slots).map { Placement(building: $0, position: $1) }
        return ScenePlan(
            placements: placements,
            villagerCount: unlocked.count / 2,
            showSmoke: state.decayStage == 0 && !unlocked.isEmpty,
            showLeaves: state.decayStage >= 2,
            desaturation: Double(state.decayStage) * 0.2
        )
    }
}
