import SpriteKit
import UIKit

// MARK: - Darkness with a hole of light around the sub

final class LightMask: SKNode {
    private let hole = SKSpriteNode()
    private var edges: [SKSpriteNode] = []
    private(set) var radius: CGFloat = 0

    override init() {
        super.init()
        hole.texture = LightMask.makeTexture()
        addChild(hole)
        for _ in 0..<4 {
            let e = SKSpriteNode(color: .black, size: CGSize(width: 10, height: 10))
            edges.append(e)
            addChild(e)
        }
        setRadius(170)
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setRadius(_ r: CGFloat) {
        radius = r
        let s = r / 0.375
        hole.size = CGSize(width: s, height: s)
        let big: CGFloat = 6000
        let off = s / 2 + big / 2 - 1
        edges[0].size = CGSize(width: big, height: big)
        edges[0].position = CGPoint(x: 0, y: off)
        edges[1].size = CGSize(width: big, height: big)
        edges[1].position = CGPoint(x: 0, y: -off)
        edges[2].size = CGSize(width: big, height: s)
        edges[2].position = CGPoint(x: -off, y: 0)
        edges[3].size = CGSize(width: big, height: s)
        edges[3].position = CGPoint(x: off, y: 0)
    }

    private static func makeTexture() -> SKTexture {
        let dim: CGFloat = 256
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: dim, height: dim), format: format)
        let img = renderer.image { ctx in
            let space = CGColorSpaceCreateDeviceRGB()
            let clear = UIColor(white: 0, alpha: 0).cgColor
            let black = UIColor(white: 0, alpha: 1).cgColor
            let colors = [clear, clear, black] as CFArray
            let locs: [CGFloat] = [0, 0.55, 1]
            if let grad = CGGradient(colorsSpace: space, colors: colors, locations: locs) {
                let c = CGPoint(x: dim / 2, y: dim / 2)
                ctx.cgContext.drawRadialGradient(grad, startCenter: c, startRadius: 0,
                                                 endCenter: c, endRadius: dim / 2,
                                                 options: [.drawsAfterEndLocation])
            }
        }
        return SKTexture(image: img)
    }
}

// MARK: - Fish

final class Fish: SKNode {
    let species: Species
    var heading: CGFloat
    var baseY: CGFloat = 0
    var startled: CGFloat = 0
    let body: SKNode
    let glow: SKNode?

    private var phase: CGFloat = CGFloat.random(in: 0...6.28)
    private var speedJitter: CGFloat = CGFloat.random(in: 0.8...1.2)
    private var bobAmp: CGFloat
    private var bobFreq: CGFloat
    private var turnTimer: CGFloat = CGFloat.random(in: 5...14)

    init(species: Species, heading: CGFloat) {
        self.species = species
        self.heading = heading
        let art = FishArtFactory.make(species)
        self.body = art.body
        self.glow = art.glow
        switch species.behavior {
        case .swimmer:
            bobAmp = CGFloat.random(in: 6...16)
            bobFreq = CGFloat.random(in: 0.8...1.6)
        case .drifter:
            bobAmp = CGFloat.random(in: 22...40)
            bobFreq = CGFloat.random(in: 0.3...0.6)
        }
        super.init()
        addChild(body)
        applyFacing()
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func applyFacing() {
        var faces: CGFloat = 0
        switch species.faces {
        case .left: faces = -1
        case .right: faces = 1
        case .neutral: faces = 0
        }
        body.xScale = faces == 0 ? 1 : heading * faces
    }

    func step(dt: CGFloat, time: CGFloat) {
        let mult: CGFloat = startled > 0 ? 2.6 : 1
        startled = max(0, startled - dt)
        turnTimer -= dt
        if turnTimer <= 0 {
            turnTimer = CGFloat.random(in: 5...14)
            if Int.random(in: 0..<3) == 0 {
                heading = -heading
                applyFacing()
            }
        }
        position.x += heading * species.speed * speedJitter * mult * dt
        position.y = baseY + sin(time * bobFreq + phase) * bobAmp
        if let g = glow {
            g.position = position
            g.xScale = heading
        }
    }
}

// MARK: - Art

enum FishArtFactory {
    static func make(_ sp: Species) -> (body: SKNode, glow: SKNode?) {
        switch sp.art {
        case .emoji(let e):
            let root = SKNode()
            let label = SKLabelNode(text: e)
            label.fontSize = sp.size
            label.verticalAlignmentMode = .center
            label.horizontalAlignmentMode = .center
            root.addChild(label)
            var glow: SKNode? = nil
            if sp.glows {
                let g = SKNode()
                let halo = SKShapeNode(circleOfRadius: sp.size * 0.7)
                halo.fillColor = sp.tier.uiColor.withAlphaComponent(0.22)
                halo.strokeColor = .clear
                halo.run(.repeatForever(.sequence([.scale(to: 1.15, duration: 1.2),
                                                   .scale(to: 0.9, duration: 1.2)])))
                g.addChild(halo)
                glow = g
            }
            return (root, glow)
        case .angler:
            return angler(sp.size)
        case .lantern:
            return lantern(sp.size)
        }
    }

    private static func pulse() -> SKAction {
        return .repeatForever(.sequence([.scale(to: 1.25, duration: 0.9),
                                         .scale(to: 0.85, duration: 0.9)]))
    }

    static func angler(_ s: CGFloat) -> (body: SKNode, glow: SKNode?) {
        let body = SKNode()
        let dark = UIColor(red: 0.17, green: 0.12, blue: 0.22, alpha: 1)
        let rim = UIColor(red: 0.50, green: 0.38, blue: 0.62, alpha: 1)

        let tailPath = CGMutablePath()
        tailPath.move(to: CGPoint(x: -s * 0.35, y: 0))
        tailPath.addLine(to: CGPoint(x: -s * 0.70, y: s * 0.24))
        tailPath.addLine(to: CGPoint(x: -s * 0.62, y: 0))
        tailPath.addLine(to: CGPoint(x: -s * 0.70, y: -s * 0.24))
        tailPath.closeSubpath()
        let tail = SKShapeNode(path: tailPath)
        tail.fillColor = dark
        tail.strokeColor = rim
        tail.lineWidth = 1.5
        body.addChild(tail)

        let torso = SKShapeNode(ellipseOf: CGSize(width: s, height: s * 0.8))
        torso.fillColor = dark
        torso.strokeColor = rim
        torso.lineWidth = 1.5
        body.addChild(torso)

        let teethPath = CGMutablePath()
        for i in 0..<5 {
            let x = s * 0.46 - CGFloat(i) * s * 0.09
            teethPath.move(to: CGPoint(x: x, y: -s * 0.03))
            teethPath.addLine(to: CGPoint(x: x - s * 0.03, y: -s * 0.17))
            teethPath.addLine(to: CGPoint(x: x - s * 0.06, y: -s * 0.03))
            teethPath.closeSubpath()
        }
        let teeth = SKShapeNode(path: teethPath)
        teeth.fillColor = .white
        teeth.strokeColor = .clear
        body.addChild(teeth)

        let eye = SKShapeNode(circleOfRadius: s * 0.08)
        eye.position = CGPoint(x: s * 0.24, y: s * 0.13)
        eye.fillColor = UIColor(red: 1, green: 0.95, blue: 0.6, alpha: 1)
        eye.strokeColor = .clear
        body.addChild(eye)
        let pupil = SKShapeNode(circleOfRadius: s * 0.035)
        pupil.position = eye.position
        pupil.fillColor = .black
        pupil.strokeColor = .clear
        body.addChild(pupil)

        let stalk = CGMutablePath()
        stalk.move(to: CGPoint(x: s * 0.22, y: s * 0.38))
        stalk.addQuadCurve(to: CGPoint(x: s * 0.72, y: s * 0.46),
                           control: CGPoint(x: s * 0.42, y: s * 0.95))
        let stalkNode = SKShapeNode(path: stalk)
        stalkNode.strokeColor = rim
        stalkNode.fillColor = .clear
        stalkNode.lineWidth = 2
        body.addChild(stalkNode)

        // The lure glows above the darkness layer so you can spot it from far away.
        let glow = SKNode()
        let lurePos = CGPoint(x: s * 0.72, y: s * 0.46)
        let halo = SKShapeNode(circleOfRadius: s * 0.22)
        halo.position = lurePos
        halo.fillColor = UIColor(red: 0.6, green: 1, blue: 0.8, alpha: 0.25)
        halo.strokeColor = .clear
        halo.run(pulse())
        glow.addChild(halo)
        let bulb = SKShapeNode(circleOfRadius: s * 0.06)
        bulb.position = lurePos
        bulb.fillColor = UIColor(red: 0.8, green: 1, blue: 0.9, alpha: 1)
        bulb.strokeColor = .clear
        glow.addChild(bulb)
        return (body, glow)
    }

    static func lantern(_ s: CGFloat) -> (body: SKNode, glow: SKNode?) {
        let body = SKNode()
        let skin = UIColor(red: 0.18, green: 0.28, blue: 0.42, alpha: 1)
        let rim = UIColor(red: 0.45, green: 0.70, blue: 0.90, alpha: 1)

        let tailPath = CGMutablePath()
        tailPath.move(to: CGPoint(x: -s * 0.40, y: 0))
        tailPath.addLine(to: CGPoint(x: -s * 0.70, y: s * 0.18))
        tailPath.addLine(to: CGPoint(x: -s * 0.70, y: -s * 0.18))
        tailPath.closeSubpath()
        let tail = SKShapeNode(path: tailPath)
        tail.fillColor = skin
        tail.strokeColor = rim
        tail.lineWidth = 1
        body.addChild(tail)

        let torso = SKShapeNode(ellipseOf: CGSize(width: s, height: s * 0.34))
        torso.fillColor = skin
        torso.strokeColor = rim
        torso.lineWidth = 1
        body.addChild(torso)

        let eye = SKShapeNode(circleOfRadius: s * 0.05)
        eye.position = CGPoint(x: s * 0.33, y: s * 0.04)
        eye.fillColor = .white
        eye.strokeColor = .clear
        body.addChild(eye)

        let glow = SKNode()
        for i in 0..<6 {
            let dot = SKShapeNode(circleOfRadius: s * 0.035)
            dot.position = CGPoint(x: -s * 0.30 + CGFloat(i) * s * 0.12, y: -s * 0.09)
            dot.fillColor = UIColor(red: 0.4, green: 1, blue: 1, alpha: 1)
            dot.strokeColor = .clear
            dot.run(.repeatForever(.sequence([.wait(forDuration: Double(i) * 0.15),
                                              .fadeAlpha(to: 0.35, duration: 0.6),
                                              .fadeAlpha(to: 1.0, duration: 0.6)])))
            glow.addChild(dot)
        }
        return (body, glow)
    }
}
