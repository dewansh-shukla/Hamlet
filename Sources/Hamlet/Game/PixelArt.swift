// Sources/Hamlet/Game/PixelArt.swift
import SpriteKit

/// Procedural 16-bit pixel sprite factory. Everything is drawn in logical
/// pixels on a CGContext, wrapped in a nearest-filtered SKTexture, and scaled
/// up so each logical pixel renders as a chunky on-screen block.
enum PixelArt {
    // Shared SNES-ish palette
    static let outline   = NSColor(calibratedRed: 0.15, green: 0.12, blue: 0.19, alpha: 1)
    static let wood      = NSColor(calibratedRed: 0.62, green: 0.42, blue: 0.24, alpha: 1)
    static let woodDark  = NSColor(calibratedRed: 0.45, green: 0.29, blue: 0.16, alpha: 1)
    static let roofRed   = NSColor(calibratedRed: 0.78, green: 0.27, blue: 0.22, alpha: 1)
    static let roofDark  = NSColor(calibratedRed: 0.58, green: 0.18, blue: 0.16, alpha: 1)
    static let stone     = NSColor(calibratedRed: 0.62, green: 0.64, blue: 0.70, alpha: 1)
    static let stoneDark = NSColor(calibratedRed: 0.45, green: 0.47, blue: 0.54, alpha: 1)
    static let straw     = NSColor(calibratedRed: 0.83, green: 0.69, blue: 0.35, alpha: 1)
    static let strawDark = NSColor(calibratedRed: 0.66, green: 0.52, blue: 0.24, alpha: 1)
    static let wall      = NSColor(calibratedRed: 0.91, green: 0.87, blue: 0.78, alpha: 1)
    static let wallShade = NSColor(calibratedRed: 0.78, green: 0.73, blue: 0.62, alpha: 1)
    static let glass     = NSColor(calibratedRed: 0.55, green: 0.80, blue: 0.92, alpha: 1)
    static let leafDark  = NSColor(calibratedRed: 0.18, green: 0.42, blue: 0.22, alpha: 1)
    static let leaf      = NSColor(calibratedRed: 0.27, green: 0.55, blue: 0.27, alpha: 1)
    static let leafLight = NSColor(calibratedRed: 0.42, green: 0.68, blue: 0.34, alpha: 1)

    /// Tiny drawing DSL: `p(x, y, w, h, color)` plots logical pixels (y-up).
    struct Pen {
        let ctx: CGContext
        func p(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: NSColor) {
            ctx.setFillColor(c.cgColor)
            ctx.fill(CGRect(x: x, y: y, width: w, height: h))
        }
        /// Horizontal run helper for triangle/staircase rows.
        func row(_ x: Int, _ y: Int, _ w: Int, _ c: NSColor) { p(x, y, w, 1, c) }
    }

    static func texture(w: Int, h: Int, draw: (Pen) -> Void) -> SKTexture {
        let image = NSImage(size: CGSize(width: w, height: h))
        image.lockFocus()
        if let ctx = NSGraphicsContext.current?.cgContext {
            ctx.interpolationQuality = .none
            draw(Pen(ctx: ctx))
        }
        image.unlockFocus()
        let tex = SKTexture(image: image)
        tex.filteringMode = .nearest
        return tex
    }

    static func sprite(w: Int, h: Int, scale: CGFloat = 3, draw: (Pen) -> Void) -> SKSpriteNode {
        let node = SKSpriteNode(texture: texture(w: w, h: h, draw: draw))
        node.size = CGSize(width: CGFloat(w) * scale, height: CGFloat(h) * scale)
        return node
    }

    // MARK: - Buildings (anchor: bottom-center, logical pixel grids)

    /// Texture + logical size for each building, keyed by Building.name.
    static func building(_ name: String) -> SKSpriteNode {
        switch name {
        case "Hut":      return sprite(w: 20, h: 18, draw: hut)
        case "House":    return sprite(w: 22, h: 20, draw: house)
        case "Well":     return sprite(w: 14, h: 16, draw: well)
        case "Windmill": return sprite(w: 16, h: 24, draw: windmillTower)
        case "Farm":     return sprite(w: 28, h: 16, draw: farm)
        case "Market":   return sprite(w: 24, h: 18, draw: market)
        case "Church":   return sprite(w: 22, h: 26, draw: church)
        case "Tower":    return sprite(w: 14, h: 28, draw: tower)
        case "Harbor":   return sprite(w: 28, h: 16, draw: harbor)
        case "Castle":   return sprite(w: 32, h: 26, draw: castle)
        default:         return sprite(w: 12, h: 12) { pen in pen.p(0, 0, 12, 12, stone) }
        }
    }

    private static func hut(_ g: Pen) {
        g.p(3, 0, 14, 8, wood); g.p(3, 0, 14, 1, woodDark); g.p(3, 0, 1, 8, woodDark)
        g.p(8, 0, 4, 6, woodDark)                                  // door
        // straw dome rows
        for (i, w) in [18, 16, 12, 8, 4].enumerated() {
            g.p((20 - w) / 2, 8 + i * 2, w, 2, i % 2 == 0 ? straw : strawDark)
        }
    }

    private static func house(_ g: Pen) {
        g.p(2, 0, 18, 11, wall); g.p(2, 0, 18, 1, wallShade); g.p(18, 0, 2, 11, wallShade)
        g.p(4, 0, 5, 7, woodDark); g.p(5, 1, 3, 5, wood)            // door
        g.p(12, 4, 5, 5, outline); g.p(13, 5, 3, 3, glass)          // window
        for (i, w) in [22, 18, 14, 10, 6].enumerated() {            // stepped roof
            g.p((22 - w) / 2, 11 + i, w, 1, i % 2 == 0 ? roofRed : roofDark)
        }
        g.p(15, 14, 3, 6, stoneDark)                                // chimney
    }

    private static func well(_ g: Pen) {
        g.p(2, 0, 10, 5, stone); g.p(2, 0, 10, 1, stoneDark)
        g.p(4, 1, 6, 3, outline)                                    // dark hole
        g.p(2, 5, 2, 7, woodDark); g.p(10, 5, 2, 7, woodDark)       // posts
        for (i, w) in [14, 10, 6].enumerated() {                    // little roof
            g.p((14 - w) / 2, 12 + i, w, 1, i % 2 == 0 ? roofRed : roofDark)
        }
    }

    private static func windmillTower(_ g: Pen) {
        for i in 0..<18 {                                           // tapered tower
            let inset = i / 6
            g.p(2 + inset, i, 12 - inset * 2, 1, i % 5 == 0 ? wallShade : wall)
        }
        g.p(6, 0, 4, 6, woodDark)                                   // door
        g.p(6, 18, 4, 4, roofDark)                                  // cap
        g.p(7, 22, 2, 2, outline)                                   // hub
    }

    /// Separate sprite so the blades can spin.
    static func windmillBlades() -> SKSpriteNode {
        sprite(w: 22, h: 22, draw: { g in
            for i in 0..<9 {                                        // X arms
                g.p(10 + i, 10 + i, 2, 2, wood); g.p(10 - i, 10 + i, 2, 2, wood)
                g.p(10 + i, 10 - i, 2, 2, wood); g.p(10 - i, 10 - i, 2, 2, wood)
            }
            g.p(9, 9, 4, 4, woodDark)
        })
    }

    private static func farm(_ g: Pen) {
        for row in 0..<4 {                                          // tilled rows
            g.p(0, row * 3, 18, 2, row % 2 == 0 ? woodDark : wood)
            for x in stride(from: 1, to: 17, by: 4) { g.p(x, row * 3 + 1, 1, 2, leafLight) }
        }
        g.p(19, 0, 9, 8, roofDark); g.p(20, 1, 7, 6, roofRed)       // small barn
        g.p(22, 1, 3, 4, outline)
        for (i, w) in [9, 5].enumerated() { g.p(19 + (9 - w) / 2, 8 + i, w, 1, woodDark) }
    }

    private static func market(_ g: Pen) {
        g.p(2, 0, 2, 10, woodDark); g.p(20, 0, 2, 10, woodDark)     // posts
        g.p(2, 4, 20, 4, wood); g.p(2, 4, 20, 1, woodDark)          // counter
        g.p(5, 0, 4, 4, woodDark); g.p(15, 0, 4, 3, strawDark)      // crates
        for x in stride(from: 0, to: 24, by: 4) {                   // striped awning
            g.p(x, 10, 4, 4, x % 8 == 0 ? roofRed : wall)
        }
        g.p(0, 13, 24, 1, roofDark)
    }

    private static func church(_ g: Pen) {
        g.p(1, 0, 12, 10, wall); g.p(1, 0, 12, 1, wallShade)        // nave
        g.p(4, 0, 4, 6, woodDark)
        for (i, w) in [14, 10, 6].enumerated() { g.p((14 - w) / 2 - 0, 10 + i, w, 1, i % 2 == 0 ? roofRed : roofDark) }
        g.p(13, 0, 8, 18, wall); g.p(19, 0, 2, 18, wallShade)       // tower
        g.p(15, 10, 4, 5, outline); g.p(16, 11, 2, 3, glass)        // arch window
        for (i, w) in [8, 4].enumerated() { g.p(13 + (8 - w) / 2, 18 + i * 2, w, 2, i % 2 == 0 ? roofDark : roofRed) }
        g.p(16, 22, 2, 4, strawDark); g.p(15, 24, 4, 1, strawDark)  // cross
    }

    private static func tower(_ g: Pen) {
        g.p(2, 0, 10, 22, stone)
        for y in stride(from: 2, to: 20, by: 5) { g.p(2, y, 10, 1, stoneDark) }
        g.p(6, 4, 2, 4, outline); g.p(6, 12, 2, 4, outline)         // arrow slits
        g.p(1, 22, 12, 2, stoneDark)                                // parapet base
        for x in stride(from: 1, to: 13, by: 4) { g.p(x, 24, 2, 4, stone) }  // crenellations
    }

    private static func harbor(_ g: Pen) {
        g.p(0, 4, 28, 3, wood)                                      // pier deck
        for x in stride(from: 1, to: 27, by: 5) { g.p(x, 0, 2, 4, woodDark) }  // pilings
        g.p(3, 7, 4, 5, strawDark); g.p(8, 7, 3, 4, woodDark)       // cargo
        g.p(22, 7, 2, 9, woodDark)                                  // mooring post
        g.p(20, 12, 6, 1, strawDark)                                // rope
    }

    private static func castle(_ g: Pen) {
        g.p(0, 0, 8, 18, stone); g.p(24, 0, 8, 18, stone)           // towers
        g.p(0, 8, 8, 1, stoneDark); g.p(24, 8, 8, 1, stoneDark)
        for x in [0, 4, 24, 28] { g.p(x, 18, 2, 3, stone) }         // tower teeth
        g.p(8, 0, 16, 12, stone); g.p(8, 11, 16, 1, stoneDark)      // wall
        for x in stride(from: 9, to: 23, by: 4) { g.p(x, 12, 2, 2, stone) }   // wall teeth
        g.p(12, 0, 8, 9, outline); g.p(13, 0, 6, 8, woodDark)       // gate
        g.p(3, 21, 1, 5, woodDark); g.p(4, 23, 4, 2, roofRed)       // flags
        g.p(28, 21, 1, 5, woodDark); g.p(24, 23, 4, 2, roofRed)
    }

    // MARK: - Nature & props

    static func pineTree() -> SKSpriteNode {
        sprite(w: 12, h: 16) { g in
            g.p(5, 0, 2, 3, woodDark)
            for (i, w) in [10, 8, 6, 4].enumerated() {
                g.p((12 - w) / 2, 3 + i * 3, w, 3, i % 2 == 0 ? leafDark : leaf)
            }
            g.p(5, 15, 2, 1, leafLight)
        }
    }

    static func roundTree() -> SKSpriteNode {
        sprite(w: 14, h: 16) { g in
            g.p(6, 0, 2, 4, woodDark)
            g.p(3, 4, 8, 2, leafDark); g.p(1, 6, 12, 6, leaf)
            g.p(3, 12, 8, 2, leafDark); g.p(3, 7, 4, 3, leafLight)
        }
    }

    static func flower(_ petal: NSColor) -> SKSpriteNode {
        sprite(w: 5, h: 7) { g in
            g.p(2, 0, 1, 4, leaf)
            g.p(1, 4, 3, 3, petal); g.p(2, 5, 1, 1, NSColor(calibratedRed: 0.98, green: 0.88, blue: 0.45, alpha: 1))
        }
    }

    static func rock() -> SKSpriteNode {
        sprite(w: 8, h: 5) { g in
            g.p(1, 0, 6, 3, stone); g.p(2, 3, 4, 2, stoneDark); g.p(0, 0, 8, 1, stoneDark)
        }
    }

    static func mushroom() -> SKSpriteNode {
        sprite(w: 7, h: 7) { g in
            g.p(2, 0, 3, 3, wall)
            g.p(0, 3, 7, 3, roofRed); g.p(1, 4, 1, 1, wall); g.p(4, 5, 1, 1, wall)
        }
    }

    static func boat() -> SKSpriteNode {
        sprite(w: 16, h: 14) { g in
            g.p(0, 2, 16, 3, woodDark); g.p(2, 0, 12, 2, wood)      // hull
            g.p(7, 5, 1, 9, woodDark)                               // mast
            for (i, w) in [7, 5, 3, 1].enumerated() { g.p(8, 5 + i * 2, w, 2, wall) }  // sail
        }
    }

    static func villager(shirt: NSColor) -> SKSpriteNode {
        sprite(w: 8, h: 14) { g in
            g.p(2, 0, 1, 4, outline); g.p(5, 0, 1, 4, outline)      // legs
            g.p(1, 4, 6, 5, shirt)                                  // body
            g.p(0, 6, 1, 2, shirt); g.p(7, 6, 1, 2, shirt)          // arms
            g.p(2, 9, 4, 4, NSColor(calibratedRed: 0.95, green: 0.78, blue: 0.62, alpha: 1))  // head
            g.p(2, 12, 4, 1, woodDark)                              // hair
        }
    }

    static func sun() -> SKSpriteNode {
        sprite(w: 14, h: 14, scale: 4) { g in
            let y = NSColor(calibratedRed: 0.99, green: 0.85, blue: 0.35, alpha: 1)
            g.p(4, 2, 6, 10, y); g.p(2, 4, 10, 6, y)                // blocky disc
            g.p(6, 0, 2, 2, y); g.p(6, 12, 2, 2, y); g.p(0, 6, 2, 2, y); g.p(12, 6, 2, 2, y)
            g.p(5, 5, 2, 2, NSColor(calibratedRed: 1, green: 0.95, blue: 0.7, alpha: 1))
        }
    }

    static func moon() -> SKSpriteNode {
        sprite(w: 12, h: 12, scale: 4) { g in
            let m = NSColor(calibratedRed: 0.92, green: 0.92, blue: 0.82, alpha: 1)
            g.p(3, 1, 6, 10, m); g.p(1, 3, 10, 6, m)
            g.p(5, 3, 6, 6, NSColor(calibratedRed: 0.80, green: 0.80, blue: 0.72, alpha: 1))
        }
    }

    static func cloud() -> SKSpriteNode {
        sprite(w: 26, h: 10, scale: 4) { g in
            let w1 = NSColor(calibratedWhite: 1, alpha: 0.92)
            let w2 = NSColor(calibratedWhite: 0.88, alpha: 0.92)
            g.p(2, 0, 22, 4, w2); g.p(0, 2, 26, 4, w1)
            g.p(6, 6, 8, 3, w1); g.p(16, 5, 6, 3, w1)
        }
    }
}
