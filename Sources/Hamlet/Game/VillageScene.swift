// Sources/Hamlet/Game/VillageScene.swift
import SpriteKit

/// Renders a ScenePlan. All game-state logic lives in ScenePlan/GameEngine;
/// this class only manages nodes, actions, particles, and the camera.
final class VillageScene: SKScene {
    private let world = SKEffectNode()              // desaturation host
    private let overlay = SKSpriteNode()            // day/night tint
    private var buildingNodes: [String: SKNode] = [:]      // building name → node
    private var smokeEmitters: [String: SKEmitterNode] = [:]
    private var glowNodes: [String: SKShapeNode] = [:]
    private var villagerNodes: [SKNode] = []
    private var leavesEmitter: SKEmitterNode?
    private var displayedPlan: ScenePlan?
    private let cam = SKCameraNode()
    private var lastDragPoint: CGPoint?

    // MARK: setup

    override func didMove(to view: SKView) {
        guard world.parent == nil else { return }
        backgroundColor = .black
        addChild(world)
        world.shouldEnableEffects = false
        paintBackground()

        overlay.size = CGSize(width: size.width * 2, height: size.height * 2)
        overlay.position = CGPoint(x: size.width / 2, y: size.height / 2)
        overlay.zPosition = 900
        overlay.color = .clear
        addChild(overlay)

        cam.position = CGPoint(x: size.width / 2, y: size.height / 2)
        camera = cam
        addChild(cam)

        refreshDayNight()
        run(.repeatForever(.sequence([.wait(forDuration: 60), .run { [weak self] in
            self?.refreshDayNight()
        }])), withKey: "daynight")

        if let plan = displayedPlan { displayedPlan = nil; apply(plan, celebrate: false) }
    }

    private func paintBackground() {
        let sky = SKSpriteNode(color: NSColor(calibratedRed: 0.45, green: 0.71, blue: 0.91, alpha: 1),
                               size: CGSize(width: size.width, height: 220))
        sky.position = CGPoint(x: size.width / 2, y: size.height - 110)
        sky.zPosition = -30
        world.addChild(sky)

        let grass = SKSpriteNode(color: NSColor(calibratedRed: 0.42, green: 0.66, blue: 0.36, alpha: 1),
                                 size: CGSize(width: size.width, height: size.height - 300))
        grass.position = CGPoint(x: size.width / 2, y: (size.height - 300) / 2 + 80)
        grass.zPosition = -20
        world.addChild(grass)

        let water = SKSpriteNode(color: NSColor(calibratedRed: 0.22, green: 0.46, blue: 0.74, alpha: 1),
                                 size: CGSize(width: size.width, height: 80))
        water.position = CGPoint(x: size.width / 2, y: 40)
        water.zPosition = -20
        world.addChild(water)

        // Fixed tree line + scattered flora (deterministic positions).
        let treeline: [(String, CGFloat, CGFloat, CGFloat)] = [
            ("🏔️", 120, 560, 56), ("🏔️", 320, 575, 64), ("🏔️", 560, 565, 58),
            ("🏔️", 800, 572, 62), ("🌲", 80, 500, 40), ("🌲", 220, 490, 34),
            ("🌳", 420, 495, 38), ("🌲", 600, 488, 36), ("🌳", 760, 498, 40),
            ("🌲", 920, 492, 34), ("🌳", 60, 200, 30), ("🌲", 940, 210, 32),
            ("🌷", 150, 180, 18), ("🌷", 860, 190, 18),
        ]
        for (emoji, x, y, sz) in treeline {
            let n = SKLabelNode(text: emoji)
            n.fontSize = sz
            n.position = CGPoint(x: x, y: y)
            n.zPosition = 600 - y / 10   // lower on screen renders in front
            world.addChild(n)
        }
        let boat = SKLabelNode(text: "⛵")
        boat.fontSize = 30
        boat.position = CGPoint(x: 200, y: 45)
        boat.zPosition = 5
        boat.run(.repeatForever(.sequence([
            .moveTo(x: 820, duration: 40), .scaleX(to: -1, duration: 0.5),
            .moveTo(x: 200, duration: 40), .scaleX(to: 1, duration: 0.5),
        ])))
        world.addChild(boat)
    }

    // MARK: sync

    func sync(state: GameState) {
        let plan = ScenePlan.make(state: state)
        guard plan != displayedPlan else { return }
        let celebrate = displayedPlan != nil   // not the initial fill
        apply(plan, celebrate: celebrate)
    }

    private func apply(_ plan: ScenePlan, celebrate: Bool) {
        defer { displayedPlan = plan }
        guard world.parent != nil else { displayedPlan = plan; return }

        // Remove buildings no longer in the plan (village reset) so the scene
        // doesn't show ghosts and re-unlocks celebrate again.
        let live = Set(plan.placements.map(\.building.name))
        for (name, node) in buildingNodes where !live.contains(name) {
            node.removeFromParent()
            buildingNodes[name] = nil
            smokeEmitters[name]?.removeFromParent()
            smokeEmitters[name] = nil
            glowNodes[name] = nil
        }
        for placement in plan.placements where buildingNodes[placement.building.name] == nil {
            addBuilding(placement, celebrate: celebrate)
        }
        syncSmoke(plan)
        syncLeaves(plan)
        syncVillagers(plan)
        world.filter = CIFilter(name: "CIColorControls",
                                parameters: [kCIInputSaturationKey: 1.0 - plan.desaturation])
        world.shouldEnableEffects = plan.desaturation > 0
        refreshDayNight()
    }

    private func addBuilding(_ placement: ScenePlan.Placement, celebrate: Bool) {
        let node = SKLabelNode(text: placement.building.emoji)
        node.fontSize = 64
        node.verticalAlignmentMode = .bottom
        node.position = placement.position
        node.zPosition = 600 - placement.position.y / 10
        let shadow = SKShapeNode(ellipseOf: CGSize(width: 56, height: 14))
        shadow.fillColor = NSColor.black.withAlphaComponent(0.25)
        shadow.strokeColor = .clear
        shadow.position = CGPoint(x: 0, y: 2)
        shadow.zPosition = -1
        node.addChild(shadow)
        world.addChild(node)
        buildingNodes[placement.building.name] = node

        if celebrate {
            node.setScale(0.05)
            node.run(.sequence([
                .scale(to: 1.18, duration: 0.28),
                .scale(to: 0.95, duration: 0.12),
                .scale(to: 1.0, duration: 0.1),
            ]))
            fireworks(at: CGPoint(x: placement.position.x, y: placement.position.y + 70))
        }
    }

    private func syncSmoke(_ plan: ScenePlan) {
        if plan.showSmoke {
            for placement in plan.placements where smokeEmitters[placement.building.name] == nil {
                guard let e = makeEmitter(symbol: "●", color: .lightGray, size: 9) else { continue }
                e.particleBirthRate = 0.7
                e.particleLifetime = 3.5
                e.particleSpeed = 26
                e.emissionAngle = .pi / 2
                e.emissionAngleRange = .pi / 8
                e.particleAlpha = 0.45
                e.particleAlphaSpeed = -0.12
                e.particleScaleSpeed = 0.08
                e.position = CGPoint(x: placement.position.x + 14, y: placement.position.y + 58)
                e.zPosition = 700
                world.addChild(e)
                smokeEmitters[placement.building.name] = e
            }
        } else {
            smokeEmitters.values.forEach { $0.removeFromParent() }
            smokeEmitters.removeAll()
        }
    }

    private func syncLeaves(_ plan: ScenePlan) {
        if plan.showLeaves, leavesEmitter == nil {
            guard let e = makeEmitter(symbol: "🍂", color: .white, size: 14) else { return }
            e.particleBirthRate = 1.5
            e.particleLifetime = 9
            e.particleSpeed = 35
            e.emissionAngle = -.pi / 2
            e.emissionAngleRange = .pi / 6
            e.particleRotationSpeed = 1.2
            e.particlePositionRange = CGVector(dx: size.width, dy: 0)
            e.position = CGPoint(x: size.width / 2, y: size.height - 60)
            e.zPosition = 800
            world.addChild(e)
            leavesEmitter = e
        } else if !plan.showLeaves {
            leavesEmitter?.removeFromParent()
            leavesEmitter = nil
        }
    }

    private func syncVillagers(_ plan: ScenePlan) {
        let faces = ["🧑‍🌾", "👩‍🌾", "👨‍🌾", "🧒", "👵"]
        while villagerNodes.count < plan.villagerCount {
            let v = SKLabelNode(text: faces[villagerNodes.count % faces.count])
            v.fontSize = 26
            v.verticalAlignmentMode = .bottom
            v.position = CGPoint(x: CGFloat.random(in: 200...800), y: CGFloat.random(in: 180...400))
            v.zPosition = 650
            world.addChild(v)
            wander(v)
            villagerNodes.append(v)
        }
        while villagerNodes.count > plan.villagerCount {
            villagerNodes.removeLast().removeFromParent()
        }
    }

    private func wander(_ node: SKNode) {
        // Villagers head toward a random building (spec §3); fall back to the
        // open land band when the village is empty.
        let target: CGPoint
        if let home = displayedPlan?.placements.randomElement()?.position {
            target = CGPoint(x: (home.x + CGFloat.random(in: -70...70)).clamped(to: 140...860),
                             y: (home.y + CGFloat.random(in: -50...50)).clamped(to: 170...420))
        } else {
            target = CGPoint(x: CGFloat.random(in: 140...860), y: CGFloat.random(in: 170...420))
        }
        let distance = hypot(target.x - node.position.x, target.y - node.position.y)
        node.xScale = target.x < node.position.x ? -1 : 1
        let walk = SKAction.move(to: target, duration: TimeInterval(distance / 35))
        walk.timingMode = .easeInEaseOut
        let bob = SKAction.sequence([.moveBy(x: 0, y: 4, duration: 0.4),
                                     .moveBy(x: 0, y: -4, duration: 0.4)])
        node.run(.sequence([walk, .repeat(bob, count: 3),
                            .wait(forDuration: .random(in: 1...4)),
                            .run { [weak self, weak node] in
                                guard let self, let node else { return }
                                self.wander(node)
                            }]))
    }

    private func fireworks(at position: CGPoint) {
        guard let e = makeEmitter(symbol: "✦", color: .systemYellow, size: 12) else { return }
        e.particleBirthRate = 220
        e.numParticlesToEmit = 36
        e.particleLifetime = 1.1
        e.particleSpeed = 130
        e.particleSpeedRange = 60
        e.emissionAngleRange = .pi * 2
        e.particleAlphaSpeed = -0.9
        e.particleColorSequence = nil
        e.particleColorBlendFactor = 1
        e.position = position
        e.zPosition = 850
        world.addChild(e)
        e.run(.sequence([.wait(forDuration: 2.5), .removeFromParent()]))
    }

    private func makeEmitter(symbol: String, color: NSColor, size: CGFloat) -> SKEmitterNode? {
        let label = SKLabelNode(text: symbol)
        label.fontSize = size
        label.fontColor = color
        guard let texture = view?.texture(from: label) else { return nil }
        let e = SKEmitterNode()
        e.particleTexture = texture
        return e
    }

    // MARK: day/night

    private func refreshDayNight() {
        let hour = Calendar.current.component(.hour, from: Date())
        let (color, alpha): (NSColor, CGFloat)
        switch VillageRenderer.skyPhase(hour: hour) {
        case .dawn:  (color, alpha) = (NSColor.orange, 0.15)
        case .day:   (color, alpha) = (NSColor.clear, 0.0)
        case .dusk:  (color, alpha) = (NSColor.purple, 0.20)
        case .night: (color, alpha) = (NSColor(calibratedRed: 0.05, green: 0.08, blue: 0.3, alpha: 1), 0.35)
        }
        overlay.colorBlendFactor = 1
        overlay.run(.colorize(with: color.withAlphaComponent(alpha), colorBlendFactor: 1, duration: 1))
        overlay.alpha = alpha == 0 ? 0 : 1

        // Warm window glows at night.
        let night = VillageRenderer.skyPhase(hour: hour) == .night
        if night {
            for (name, node) in buildingNodes where glowNodes[name] == nil {
                let glow = SKShapeNode(circleOfRadius: 7)
                glow.fillColor = NSColor.yellow.withAlphaComponent(0.55)
                glow.strokeColor = .clear
                glow.glowWidth = 6
                glow.position = CGPoint(x: 10, y: 22)
                glow.zPosition = 1
                node.addChild(glow)
                glowNodes[name] = glow
            }
        } else {
            glowNodes.values.forEach { $0.removeFromParent() }
            glowNodes.removeAll()
        }
    }

    // MARK: camera

    override func mouseDown(with event: NSEvent) { lastDragPoint = event.location(in: self) }

    override func mouseDragged(with event: NSEvent) {
        guard let last = lastDragPoint else { return }
        let p = event.location(in: self)
        cam.position.x -= (p.x - last.x)
        cam.position.y -= (p.y - last.y)
        clampCamera()
        // Re-anchor so a clamped pan doesn't re-apply truncated movement next event.
        lastDragPoint = event.location(in: self)
    }

    override func mouseUp(with event: NSEvent) { lastDragPoint = nil }

    override func scrollWheel(with event: NSEvent) {
        let newScale = (cam.xScale - event.scrollingDeltaY * 0.01).clamped(to: 0.5...2.0)
        cam.setScale(newScale)
        clampCamera()
    }

    private func clampCamera() {
        let halfW = size.width * cam.xScale / 2
        let halfH = size.height * cam.yScale / 2
        cam.position.x = cam.position.x.clamped(to: min(halfW, size.width - halfW)...max(halfW, size.width - halfW))
        cam.position.y = cam.position.y.clamped(to: min(halfH, size.height - halfH)...max(halfH, size.height - halfH))
    }
}

private extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
