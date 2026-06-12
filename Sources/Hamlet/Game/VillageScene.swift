// Sources/Hamlet/Game/VillageScene.swift
import SpriteKit

/// Renders a ScenePlan in procedural 16-bit pixel art (see PixelArt.swift).
/// All game-state logic lives in ScenePlan/GameEngine; this class only
/// manages nodes, actions, particles, and the camera.
final class VillageScene: SKScene {
    private let world = SKEffectNode()              // desaturation host
    private let overlay = SKSpriteNode()            // subtle day/night tint
    private let skyNode = SKSpriteNode()            // banded gradient per phase
    private let mountainsNode = SKSpriteNode()
    private let grassNode = SKSpriteNode()          // noise + baked dirt path
    private let waterNode = SKSpriteNode()          // banded river + shore
    private var celestial: SKSpriteNode?            // pixel sun / moon
    private var cloudNodes: [SKSpriteNode] = []
    private var starNodes: [SKShapeNode] = []
    private var fireflyNodes: [SKShapeNode] = []
    private var buildingNodes: [String: SKNode] = [:]      // building name → node
    private var smokeEmitters: [String: SKEmitterNode] = [:]
    private var glowNodes: [String: SKShapeNode] = [:]
    private var villagerNodes: [SKNode] = []
    private var leavesEmitter: SKEmitterNode?
    private var displayedPlan: ScenePlan?
    private let cam = SKCameraNode()
    private var lastDragPoint: CGPoint?
    private var isNight = false

    /// Sprites that take the per-phase tint via colorBlendFactor.
    private var tintableNodes: [SKSpriteNode] {
        [mountainsNode, grassNode, waterNode] + cloudNodes
    }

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
        // ----- sky: 8 dithered horizontal bands, retextured per phase -----
        skyNode.size = CGSize(width: size.width, height: 320)
        skyNode.position = CGPoint(x: size.width / 2, y: size.height - 160)
        skyNode.zPosition = -40
        world.addChild(skyNode)

        // ----- stars (night only) -----
        let starSpots: [(CGFloat, CGFloat)] = [
            (180, 660), (260, 615), (420, 655), (520, 600), (640, 665),
            (720, 620), (840, 650), (930, 605), (370, 590), (580, 640),
        ]
        for (x, y) in starSpots {
            let star = SKShapeNode(rectOf: CGSize(width: 3, height: 3))
            star.fillColor = NSColor(calibratedWhite: 1, alpha: 0.9)
            star.strokeColor = .clear
            star.position = CGPoint(x: x, y: y)
            star.zPosition = -39
            star.isHidden = true
            star.run(.repeatForever(.sequence([
                .fadeAlpha(to: 0.4, duration: .random(in: 0.8...1.6)),
                .fadeAlpha(to: 1.0, duration: .random(in: 0.8...1.6)),
            ])), withKey: "twinkle")
            world.addChild(star)
            starNodes.append(star)
        }

        // ----- blocky clouds -----
        for (i, spot) in [(200, 645), (560, 605), (820, 660)].enumerated() {
            let cloud = PixelArt.cloud()
            cloud.position = CGPoint(x: CGFloat(spot.0), y: CGFloat(spot.1))
            cloud.zPosition = -36
            cloud.setScale(i == 1 ? 0.7 : 1.0)
            let speed: TimeInterval = 100 + Double(i) * 30
            cloud.run(.repeatForever(.sequence([
                .moveTo(x: size.width + 120, duration: speed * 0.6),
                .run { cloud.position.x = -120 },
                .moveTo(x: CGFloat(spot.0), duration: speed * 0.4),
            ])))
            world.addChild(cloud)
            cloudNodes.append(cloud)
        }

        // ----- stepped pixel mountains -----
        let mw = 250, mh = 50   // logical pixels, ×4 on screen
        mountainsNode.texture = PixelArt.texture(w: mw, h: mh) { g in
            // (centerX, peakHeight, body, shade)
            let peaks: [(Int, Int, NSColor, NSColor)] = [
                (35, 38, PixelArt.stoneDark, PixelArt.stone),
                (95, 48, PixelArt.stone, PixelArt.stoneDark),
                (160, 40, PixelArt.stoneDark, PixelArt.stone),
                (218, 46, PixelArt.stone, PixelArt.stoneDark),
            ]
            for (cx, h, body, shade) in peaks {
                for y in 0..<h {
                    let halfWidth = (h - y) * 38 / h / 2 + 2
                    g.row(cx - halfWidth, y, halfWidth * 2, y > h - 10 ? .white : body)
                    g.row(cx, y, halfWidth, y > h - 10 ? NSColor(calibratedWhite: 0.88, alpha: 1) : shade)
                }
            }
        }
        mountainsNode.size = CGSize(width: CGFloat(mw) * 4, height: CGFloat(mh) * 4)
        mountainsNode.position = CGPoint(x: size.width / 2, y: 470 + CGFloat(mh) * 2)
        mountainsNode.zPosition = -35
        world.addChild(mountainsNode)

        // ----- grass: two-tone noise + horizon strip + baked path -----
        let gw = 250, gh = 105   // ×4 → 1000×420, covers y 60–480
        grassNode.texture = PixelArt.texture(w: gw, h: gh) { g in
            g.p(0, 0, gw, gh, NSColor(calibratedRed: 0.33, green: 0.55, blue: 0.30, alpha: 1))
            // deterministic two-tone noise
            for i in 0..<900 {
                let x = (i * 37 + 11) % gw
                let y = (i * 53 + 7) % gh
                let light = (i * 7) % 5 < 2
                g.p(x, y, 1, 1, light
                    ? NSColor(calibratedRed: 0.40, green: 0.63, blue: 0.34, alpha: 1)
                    : NSColor(calibratedRed: 0.28, green: 0.49, blue: 0.26, alpha: 1))
            }
            // grass tufts
            for i in 0..<70 {
                let x = (i * 89 + 23) % (gw - 2)
                let y = (i * 41 + 13) % (gh - 8) + 4
                g.p(x, y, 1, 2, PixelArt.leafLight); g.p(x + 1, y, 1, 1, PixelArt.leafLight)
            }
            // lighter horizon strip
            g.p(0, gh - 4, gw, 4, NSColor(calibratedRed: 0.43, green: 0.66, blue: 0.37, alpha: 1))
            // dirt path: chunky vertical wander, village green → river dock
            var px = 122
            var y = gh - 1
            var i = 0
            while y >= 0 {
                let width = 9
                g.p(px - 1, y, width + 2, 1, NSColor(calibratedRed: 0.52, green: 0.42, blue: 0.30, alpha: 1))
                g.p(px, y, width, 1, NSColor(calibratedRed: 0.72, green: 0.61, blue: 0.44, alpha: 1))
                // deterministic gentle wander
                if i % 7 == 3 { px += [1, -1, 1, 0, -1][i % 5] * 2 }
                px = max(105, min(140, px))
                y -= 1; i += 1
            }
        }
        grassNode.size = CGSize(width: CGFloat(gw) * 4, height: CGFloat(gh) * 4)
        grassNode.position = CGPoint(x: size.width / 2, y: 60 + CGFloat(gh) * 2)
        grassNode.zPosition = -30
        world.addChild(grassNode)

        // ----- banded river with pixel shore -----
        let ww = 250, wh = 18    // ×4 → 1000×72, covers y 0–72
        waterNode.texture = PixelArt.texture(w: ww, h: wh) { g in
            g.p(0, 0, ww, wh, NSColor(calibratedRed: 0.20, green: 0.40, blue: 0.68, alpha: 1))
            g.p(0, wh - 6, ww, 3, NSColor(calibratedRed: 0.28, green: 0.50, blue: 0.78, alpha: 1))
            g.p(0, wh - 3, ww, 1, NSColor(calibratedRed: 0.84, green: 0.77, blue: 0.58, alpha: 1)) // sand
            g.p(0, wh - 2, ww, 2, NSColor(calibratedRed: 0.43, green: 0.66, blue: 0.37, alpha: 1)) // grass lip
            // wave dashes
            for i in 0..<26 {
                let x = (i * 67 + 19) % (ww - 6)
                let y = (i * 31 + 5) % (wh - 8) + 2
                g.p(x, y, 4, 1, NSColor(calibratedRed: 0.45, green: 0.66, blue: 0.90, alpha: 1))
            }
        }
        waterNode.size = CGSize(width: CGFloat(ww) * 4, height: CGFloat(wh) * 4)
        waterNode.position = CGPoint(x: size.width / 2, y: CGFloat(wh) * 2)
        waterNode.zPosition = -28
        world.addChild(waterNode)

        // ----- fireflies (night only) -----
        for i in 0..<6 {
            let fly = SKShapeNode(rectOf: CGSize(width: 3, height: 3))
            fly.fillColor = NSColor(calibratedRed: 1, green: 0.95, blue: 0.55, alpha: 0.9)
            fly.strokeColor = .clear
            fly.glowWidth = 4
            fly.position = CGPoint(x: CGFloat(150 + i * 140), y: CGFloat(160 + (i % 3) * 90))
            fly.zPosition = 640
            fly.isHidden = true
            fly.run(.repeatForever(.sequence([
                .group([.moveBy(x: .random(in: -30...30), y: .random(in: -16...16), duration: 2.2),
                        .fadeAlpha(to: 0.3, duration: 2.2)]),
                .group([.moveBy(x: .random(in: -30...30), y: .random(in: -16...16), duration: 2.2),
                        .fadeAlpha(to: 1.0, duration: 2.2)]),
            ])))
            world.addChild(fly)
            fireflyNodes.append(fly)
        }

        // ----- trees and props (pixel sprites, deterministic spots) -----
        let props: [(SKSpriteNode, CGFloat, CGFloat)] = [
            (PixelArt.pineTree(), 80, 430), (PixelArt.pineTree(), 220, 415),
            (PixelArt.roundTree(), 420, 425), (PixelArt.pineTree(), 600, 412),
            (PixelArt.roundTree(), 760, 428), (PixelArt.pineTree(), 920, 418),
            (PixelArt.roundTree(), 60, 195), (PixelArt.pineTree(), 940, 205),
            (PixelArt.flower(PixelArt.roofRed), 150, 178), (PixelArt.flower(PixelArt.roofRed), 860, 188),
            (PixelArt.flower(NSColor(calibratedRed: 0.95, green: 0.75, blue: 0.25, alpha: 1)), 350, 192),
            (PixelArt.flower(NSColor(calibratedRed: 0.85, green: 0.55, blue: 0.85, alpha: 1)), 480, 158),
            (PixelArt.mushroom(), 550, 165), (PixelArt.rock(), 250, 148),
            (PixelArt.rock(), 700, 182), (PixelArt.flower(PixelArt.roofRed), 120, 318),
        ]
        for (node, x, y) in props {
            node.anchorPoint = CGPoint(x: 0.5, y: 0)
            node.position = CGPoint(x: x, y: y)
            node.zPosition = 600 - y / 10   // lower on screen renders in front
            world.addChild(node)
        }

        let boat = PixelArt.boat()
        boat.anchorPoint = CGPoint(x: 0.5, y: 0)
        boat.position = CGPoint(x: 200, y: 22)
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
        let node = PixelArt.building(placement.building.name)
        node.anchorPoint = CGPoint(x: 0.5, y: 0)
        node.position = placement.position
        node.zPosition = 600 - placement.position.y / 10

        let shadow = SKShapeNode(ellipseOf: CGSize(width: node.size.width * 0.9, height: 12))
        shadow.fillColor = NSColor.black.withAlphaComponent(0.22)
        shadow.strokeColor = .clear
        shadow.position = CGPoint(x: 0, y: 2)
        shadow.zPosition = -1
        node.addChild(shadow)

        if placement.building.name == "Windmill" {
            let blades = PixelArt.windmillBlades()
            blades.position = CGPoint(x: 0, y: node.size.height - 6)
            blades.zPosition = 1
            blades.run(.repeatForever(.rotate(byAngle: -.pi * 2, duration: 9)))
            node.addChild(blades)
        }

        world.addChild(node)
        buildingNodes[placement.building.name] = node

        if celebrate {
            node.setScale(0.05)
            node.run(.sequence([
                .scale(to: 1.18, duration: 0.28),
                .scale(to: 0.95, duration: 0.12),
                .scale(to: 1.0, duration: 0.1),
            ]))
            fireworks(at: CGPoint(x: placement.position.x, y: placement.position.y + node.size.height + 20))
        }
    }

    private func syncSmoke(_ plan: ScenePlan) {
        if plan.showSmoke {
            for placement in plan.placements where smokeEmitters[placement.building.name] == nil {
                guard let node = buildingNodes[placement.building.name],
                      let e = squareEmitter(color: .lightGray, px: 3) else { continue }
                e.particleBirthRate = 0.7
                e.particleLifetime = 3.5
                e.particleSpeed = 26
                e.emissionAngle = .pi / 2
                e.emissionAngleRange = .pi / 8
                e.particleAlpha = 0.45
                e.particleAlphaSpeed = -0.12
                e.particleScaleSpeed = 0.25
                e.position = CGPoint(x: placement.position.x + 10,
                                     y: placement.position.y + node.frame.height - 4)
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
            guard let e = squareEmitter(color: NSColor(calibratedRed: 0.80, green: 0.48, blue: 0.20, alpha: 1), px: 4) else { return }
            e.particleBirthRate = 1.8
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
        let shirts: [NSColor] = [
            NSColor(calibratedRed: 0.30, green: 0.50, blue: 0.75, alpha: 1),
            NSColor(calibratedRed: 0.75, green: 0.35, blue: 0.30, alpha: 1),
            NSColor(calibratedRed: 0.40, green: 0.62, blue: 0.35, alpha: 1),
            NSColor(calibratedRed: 0.70, green: 0.55, blue: 0.25, alpha: 1),
            NSColor(calibratedRed: 0.55, green: 0.40, blue: 0.65, alpha: 1),
        ]
        while villagerNodes.count < plan.villagerCount {
            let v = PixelArt.villager(shirt: shirts[villagerNodes.count % shirts.count])
            v.anchorPoint = CGPoint(x: 0.5, y: 0)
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
        // Villagers head toward a random building; fall back to open land.
        let target: CGPoint
        if let home = displayedPlan?.placements.randomElement()?.position {
            target = CGPoint(x: (home.x + CGFloat.random(in: -70...70)).clamped(to: 140...860),
                             y: (home.y + CGFloat.random(in: -50...50)).clamped(to: 170...420))
        } else {
            target = CGPoint(x: CGFloat.random(in: 140...860), y: CGFloat.random(in: 170...420))
        }
        let distance = hypot(target.x - node.position.x, target.y - node.position.y)
        node.xScale = target.x < node.position.x ? -abs(node.xScale) : abs(node.xScale)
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
        guard let e = squareEmitter(color: .systemYellow, px: 3) else { return }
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

    /// Chunky square particle texture — pixel-art friendly.
    private func squareEmitter(color: NSColor, px: Int) -> SKEmitterNode? {
        let e = SKEmitterNode()
        e.particleTexture = PixelArt.texture(w: px, h: px) { g in g.p(0, 0, px, px, .white) }
        e.particleColor = color
        e.particleColorBlendFactor = 1
        e.particleScale = 3
        return e
    }

    // MARK: day/night

    private func refreshDayNight() {
        let hour = Calendar.current.component(.hour, from: Date())
        let phase = VillageRenderer.skyPhase(hour: hour)

        struct Palette {
            let skyTop: NSColor, skyBottom: NSColor
            let terrainTint: NSColor, terrainBlend: CGFloat
            let overlayTint: NSColor, overlayAlpha: CGFloat
            let night: Bool
        }
        let p: Palette
        switch phase {
        case .day: p = Palette(
            skyTop: NSColor(calibratedRed: 0.25, green: 0.50, blue: 0.85, alpha: 1),
            skyBottom: NSColor(calibratedRed: 0.62, green: 0.82, blue: 0.95, alpha: 1),
            terrainTint: .white, terrainBlend: 0,
            overlayTint: .clear, overlayAlpha: 0, night: false)
        case .dawn: p = Palette(
            skyTop: NSColor(calibratedRed: 0.42, green: 0.32, blue: 0.55, alpha: 1),
            skyBottom: NSColor(calibratedRed: 0.96, green: 0.66, blue: 0.42, alpha: 1),
            terrainTint: NSColor(calibratedRed: 1.0, green: 0.72, blue: 0.45, alpha: 1), terrainBlend: 0.16,
            overlayTint: .orange, overlayAlpha: 0.05, night: false)
        case .dusk: p = Palette(
            skyTop: NSColor(calibratedRed: 0.20, green: 0.14, blue: 0.38, alpha: 1),
            skyBottom: NSColor(calibratedRed: 0.82, green: 0.42, blue: 0.34, alpha: 1),
            terrainTint: NSColor(calibratedRed: 0.55, green: 0.38, blue: 0.60, alpha: 1), terrainBlend: 0.20,
            overlayTint: .purple, overlayAlpha: 0.06, night: false)
        case .night: p = Palette(
            skyTop: NSColor(calibratedRed: 0.02, green: 0.04, blue: 0.12, alpha: 1),
            skyBottom: NSColor(calibratedRed: 0.12, green: 0.18, blue: 0.35, alpha: 1),
            terrainTint: NSColor(calibratedRed: 0.10, green: 0.14, blue: 0.30, alpha: 1), terrainBlend: 0.45,
            overlayTint: NSColor(calibratedRed: 0.05, green: 0.08, blue: 0.30, alpha: 1), overlayAlpha: 0.06,
            night: true)
        }

        // Banded sky: 8 hard steps between bottom and top color — retro dither.
        skyNode.texture = PixelArt.texture(w: 4, h: 80) { g in
            for band in 0..<8 {
                let t = CGFloat(band) / 7
                let c = NSColor(
                    calibratedRed: p.skyBottom.redComponent + (p.skyTop.redComponent - p.skyBottom.redComponent) * t,
                    green: p.skyBottom.greenComponent + (p.skyTop.greenComponent - p.skyBottom.greenComponent) * t,
                    blue: p.skyBottom.blueComponent + (p.skyTop.blueComponent - p.skyBottom.blueComponent) * t,
                    alpha: 1)
                g.p(0, band * 10, 4, 10, c)
            }
        }

        for sprite in tintableNodes {
            sprite.color = p.terrainTint
            sprite.colorBlendFactor = p.terrainBlend
        }
        overlay.color = p.overlayTint.withAlphaComponent(p.overlayAlpha)
        overlay.alpha = p.overlayAlpha == 0 ? 0 : 1

        if p.night != isNight || celestial == nil {
            celestial?.removeFromParent()
            let c = p.night ? PixelArt.moon() : PixelArt.sun()
            c.position = CGPoint(x: 95, y: 610)
            c.zPosition = -37
            world.addChild(c)
            celestial = c
        }
        isNight = p.night

        // isHidden, not alpha — these nodes' actions permanently animate alpha.
        for star in starNodes { star.isHidden = !p.night }
        for fly in fireflyNodes { fly.isHidden = !p.night }
        cloudNodes.forEach { $0.alpha = p.night ? 0.3 : 1.0 }

        // Warm window glows at night.
        if p.night {
            for (name, node) in buildingNodes where glowNodes[name] == nil {
                let glow = SKShapeNode(rectOf: CGSize(width: 10, height: 10))
                glow.fillColor = NSColor.yellow.withAlphaComponent(0.5)
                glow.strokeColor = .clear
                glow.glowWidth = 6
                glow.position = CGPoint(x: 6, y: 18)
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
