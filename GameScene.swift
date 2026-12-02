import SpriteKit
import UIKit
import AudioToolbox

let pxPerM: CGFloat = 10            // 10 points of world = 1 metre of depth
let worldHalfWidth: CGFloat = 1200

final class GameScene: SKScene {
    var state: GameState!

    // Layers (z order: background < fish < darkness < effects/sub < camera flash)
    private let bgLayer = SKNode()
    private let fishLayer = SKNode()
    private let darkLayer = SKNode()
    private let fxLayer = SKNode()
    private let cam = SKCameraNode()

    private let mask = LightMask()
    private let sub = SKNode()
    private let viewfinder = SKNode()
    private let vfShape = SKShapeNode()
    private let flash = SKSpriteNode(color: .white, size: CGSize(width: 4000, height: 4000))
    private var rays: [SKShapeNode] = []
    private var specks: [SKSpriteNode] = []
    private var fishNodes: [Fish] = []

    private var vel = CGVector.zero
    private var facing: CGFloat = 1
    private var lastUpdate: TimeInterval = 0
    private var time: CGFloat = 0
    private var lastPhase: GameState.Phase = .docked
    private var oxygenLeft: CGFloat = 90
    private var hasDived = false
    private var hudTimer: CGFloat = 0
    private var spawnTimer: CGFloat = 0
    private var bubbleTimer: CGFloat = 0
    private var snapCooldown: CGFloat = 0
    private var activeTouch: UITouch?
    private var touchPoint: CGPoint?
    private var built = false

    private var depthM: Double { max(0, Double(-sub.position.y / pxPerM)) }

    // MARK: - Setup

    override func didMove(to view: SKView) {
        guard !built else { return }
        built = true
        anchorPoint = CGPoint(x: 0.5, y: 0.5)
        scaleMode = .resizeFill
        backgroundColor = UIColor(red: 0.10, green: 0.58, blue: 0.85, alpha: 1)

        bgLayer.zPosition = 0
        fishLayer.zPosition = 10
        darkLayer.zPosition = 50
        fxLayer.zPosition = 100
        cam.zPosition = 200
        addChild(bgLayer)
        addChild(fishLayer)
        addChild(darkLayer)
        addChild(fxLayer)
        addChild(cam)
        camera = cam

        buildSurface()
        buildFloor()
        buildRaysAndSpecks()
        buildSub()
        buildViewfinder()

        darkLayer.addChild(mask)

        flash.alpha = 0
        flash.zPosition = 10
        cam.addChild(flash)

        sub.position = CGPoint(x: 0, y: -12)
        cam.position = sub.position

        for _ in 0..<8 { spawnFish(onscreen: true) }
    }

    private func buildSurface() {
        let sky = SKSpriteNode(color: UIColor(red: 0.62, green: 0.84, blue: 1.0, alpha: 1),
                               size: CGSize(width: 9000, height: 3000))
        sky.anchorPoint = CGPoint(x: 0.5, y: 0)
        sky.zPosition = -5
        bgLayer.addChild(sky)

        let sun = SKShapeNode(circleOfRadius: 46)
        sun.fillColor = UIColor(red: 1, green: 0.93, blue: 0.55, alpha: 1)
        sun.strokeColor = .clear
        sun.position = CGPoint(x: 260, y: 340)
        bgLayer.addChild(sun)

        let clouds: [(CGFloat, CGFloat, CGFloat)] = [(-300, 260, 1.0), (120, 430, 1.4), (-140, 580, 0.9)]
        for c in clouds {
            let cloud = SKNode()
            let offsets: [(CGFloat, CGFloat, CGFloat)] = [(-40, 0, 70), (0, 10, 90), (45, -2, 70)]
            for o in offsets {
                let e = SKShapeNode(ellipseOf: CGSize(width: o.2, height: o.2 * 0.5))
                e.fillColor = UIColor(white: 1, alpha: 0.9)
                e.strokeColor = .clear
                e.position = CGPoint(x: o.0, y: o.1)
                cloud.addChild(e)
            }
            cloud.position = CGPoint(x: c.0, y: c.1)
            cloud.setScale(c.2)
            bgLayer.addChild(cloud)
        }

        // Waves (wavelength 80 so the loop is seamless)
        let wave = SKShapeNode()
        let path = CGMutablePath()
        path.move(to: CGPoint(x: -1500, y: 0))
        var x: CGFloat = -1500
        while x <= 1500 {
            let y = sin(x / 80 * 2 * CGFloat.pi) * 4
            path.addLine(to: CGPoint(x: x, y: y))
            x += 8
        }
        wave.path = path
        wave.strokeColor = UIColor(white: 1, alpha: 0.7)
        wave.lineWidth = 3
        wave.zPosition = 3
        wave.run(.repeatForever(.sequence([.moveBy(x: 80, y: 0, duration: 4),
                                           .moveBy(x: -80, y: 0, duration: 0)])))
        bgLayer.addChild(wave)

        // Research vessel
        let boat = SKNode()
        boat.zPosition = 4
        let hullPath = CGMutablePath()
        hullPath.move(to: CGPoint(x: -120, y: 22))
        hullPath.addLine(to: CGPoint(x: 120, y: 22))
        hullPath.addLine(to: CGPoint(x: 85, y: -20))
        hullPath.addLine(to: CGPoint(x: -85, y: -20))
        hullPath.closeSubpath()
        let hull = SKShapeNode(path: hullPath)
        hull.fillColor = UIColor(red: 0.82, green: 0.22, blue: 0.20, alpha: 1)
        hull.strokeColor = UIColor(white: 0.15, alpha: 1)
        hull.lineWidth = 2
        boat.addChild(hull)
        let cabin = SKShapeNode(rectOf: CGSize(width: 70, height: 44), cornerRadius: 4)
        cabin.fillColor = .white
        cabin.strokeColor = UIColor(white: 0.5, alpha: 1)
        cabin.position = CGPoint(x: -30, y: 44)
        boat.addChild(cabin)
        let window = SKShapeNode(rectOf: CGSize(width: 40, height: 14), cornerRadius: 3)
        window.fillColor = UIColor(red: 0.45, green: 0.75, blue: 0.95, alpha: 1)
        window.strokeColor = .clear
        window.position = CGPoint(x: -30, y: 48)
        boat.addChild(window)
        let crane = SKShapeNode(rectOf: CGSize(width: 6, height: 70))
        crane.fillColor = UIColor(white: 0.25, alpha: 1)
        crane.strokeColor = .clear
        crane.position = CGPoint(x: 70, y: 56)
        boat.addChild(crane)
        boat.run(.repeatForever(.sequence([.moveBy(x: 0, y: 3, duration: 1.6),
                                           .moveBy(x: 0, y: -3, duration: 1.6)])))
        bgLayer.addChild(boat)
    }

    private func buildFloor() {
        let floorY: CGFloat = -1730 * pxPerM
        let p = CGMutablePath()
        p.move(to: CGPoint(x: -1400, y: floorY - 3000))
        var fx: CGFloat = -1400
        while fx <= 1400 {
            p.addLine(to: CGPoint(x: fx, y: floorY + CGFloat.random(in: 0...110)))
            fx += 100
        }
        p.addLine(to: CGPoint(x: 1400, y: floorY - 3000))
        p.closeSubpath()
        let floor = SKShapeNode(path: p)
        floor.fillColor = UIColor(red: 0.07, green: 0.05, blue: 0.07, alpha: 1)
        floor.strokeColor = .clear
        floor.zPosition = 2
        bgLayer.addChild(floor)
    }

    private func buildRaysAndSpecks() {
        for i in 0..<6 {
            let x = CGFloat(i) * 380 - 1000
            let p = CGMutablePath()
            p.move(to: CGPoint(x: x, y: 0))
            p.addLine(to: CGPoint(x: x + 70, y: 0))
            p.addLine(to: CGPoint(x: x + 330, y: -1800))
            p.addLine(to: CGPoint(x: x + 190, y: -1800))
            p.closeSubpath()
            let r = SKShapeNode(path: p)
            r.fillColor = UIColor(white: 1, alpha: 0.12)
            r.strokeColor = .clear
            r.zPosition = 1
            bgLayer.addChild(r)
            rays.append(r)
        }
        for _ in 0..<70 {
            let s = SKSpriteNode(color: UIColor(white: 1, alpha: 0.35), size: CGSize(width: 2.5, height: 2.5))
            s.position = CGPoint(x: CGFloat.random(in: -500...500), y: CGFloat.random(in: -500...(-20)))
            s.zPosition = 5
            bgLayer.addChild(s)
            specks.append(s)
        }
    }

    private func buildSub() {
        sub.zPosition = 10
        let hull = SKShapeNode(circleOfRadius: 26)
        hull.fillColor = UIColor(red: 0.30, green: 0.34, blue: 0.40, alpha: 1)
        hull.strokeColor = UIColor(red: 0.85, green: 0.68, blue: 0.25, alpha: 1)
        hull.lineWidth = 3
        sub.addChild(hull)

        let band = SKShapeNode(circleOfRadius: 19)
        band.fillColor = .clear
        band.strokeColor = UIColor(white: 1, alpha: 0.12)
        band.lineWidth = 1.5
        sub.addChild(band)

        let windowRing = SKShapeNode(circleOfRadius: 12)
        windowRing.position = CGPoint(x: 8, y: 4)
        windowRing.fillColor = UIColor(red: 0.55, green: 0.90, blue: 1.0, alpha: 0.95)
        windowRing.strokeColor = UIColor(red: 0.85, green: 0.68, blue: 0.25, alpha: 1)
        windowRing.lineWidth = 2.5
        sub.addChild(windowRing)

        let hatch = SKShapeNode(rectOf: CGSize(width: 16, height: 6), cornerRadius: 2)
        hatch.position = CGPoint(x: -4, y: 27)
        hatch.fillColor = UIColor(red: 0.85, green: 0.68, blue: 0.25, alpha: 1)
        hatch.strokeColor = .clear
        sub.addChild(hatch)

        let lamp = SKShapeNode(circleOfRadius: 4.5)
        lamp.position = CGPoint(x: 25, y: -8)
        lamp.fillColor = UIColor(red: 1, green: 0.95, blue: 0.6, alpha: 1)
        lamp.strokeColor = .clear
        sub.addChild(lamp)

        let prop = SKShapeNode(rectOf: CGSize(width: 4, height: 20))
        prop.position = CGPoint(x: -31, y: 0)
        prop.fillColor = UIColor(white: 0.7, alpha: 1)
        prop.strokeColor = .clear
        prop.run(.repeatForever(.rotate(byAngle: CGFloat.pi * 2, duration: 0.35)))
        sub.addChild(prop)

        fxLayer.addChild(sub)
    }

    private func buildViewfinder() {
        let w: CGFloat = 190
        let h: CGFloat = 130
        let l: CGFloat = 26
        let x0 = -w / 2
        let x1 = w / 2
        let y0 = -h / 2
        let y1 = h / 2
        let p = CGMutablePath()
        p.move(to: CGPoint(x: x0, y: y1 - l))
        p.addLine(to: CGPoint(x: x0, y: y1))
        p.addLine(to: CGPoint(x: x0 + l, y: y1))
        p.move(to: CGPoint(x: x1 - l, y: y1))
        p.addLine(to: CGPoint(x: x1, y: y1))
        p.addLine(to: CGPoint(x: x1, y: y1 - l))
        p.move(to: CGPoint(x: x1, y: y0 + l))
        p.addLine(to: CGPoint(x: x1, y: y0))
        p.addLine(to: CGPoint(x: x1 - l, y: y0))
        p.move(to: CGPoint(x: x0 + l, y: y0))
        p.addLine(to: CGPoint(x: x0, y: y0))
        p.addLine(to: CGPoint(x: x0, y: y0 + l))
        p.move(to: CGPoint(x: -7, y: 0))
        p.addLine(to: CGPoint(x: 7, y: 0))
        p.move(to: CGPoint(x: 0, y: -7))
        p.addLine(to: CGPoint(x: 0, y: 7))
        vfShape.path = p
        vfShape.fillColor = .clear
        vfShape.strokeColor = UIColor(white: 1, alpha: 0.7)
        vfShape.lineWidth = 2.5
        vfShape.lineCap = .round
        viewfinder.addChild(vfShape)
        viewfinder.zPosition = 11
        viewfinder.isHidden = true
        fxLayer.addChild(viewfinder)
    }

    // MARK: - Touch (drag anywhere: the sub swims toward your finger)

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard activeTouch == nil, let t = touches.first else { return }
        activeTouch = t
        touchPoint = t.location(in: view)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let t = activeTouch, touches.contains(t) {
            touchPoint = t.location(in: view)
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let t = activeTouch, touches.contains(t) {
            activeTouch = nil
            touchPoint = nil
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        touchesEnded(touches, with: event)
    }

    // MARK: - Update loop

    override func update(_ currentTime: TimeInterval) {
        guard built, state != nil, size.width > 0 else { return }
        let dt: CGFloat = lastUpdate == 0 ? 0 : CGFloat(min(currentTime - lastUpdate, 0.05))
        lastUpdate = currentTime
        guard dt > 0 else { return }
        time += dt
        snapCooldown = max(0, snapCooldown - dt)

        if state.phase != lastPhase {
            if state.phase == .diving { beginDive() }
            lastPhase = state.phase
        }

        switch state.phase {
        case .docked:
            vel = .zero
            let k = min(1, dt * 4)
            sub.position.x += (0 - sub.position.x) * k
            sub.position.y += (-12 - sub.position.y) * k
        case .diving:
            steer(dt)
            oxygenLeft -= dt
            if oxygenLeft <= 0 {
                oxygenLeft = 0
                state.phase = .rescue
                state.showToast(icon: "🆘", title: "Out of air!",
                                subtitle: "Emergency ascent. Photos will be water damaged.", seconds: 3)
                UINotificationFeedbackGenerator().notificationOccurred(.error)
            }
            if depthM > 10 { hasDived = true }
            if hasDived && depthM < 3.5 {
                state.finishDive(rescued: false)
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
        case .rescue:
            sub.position.x += (0 - sub.position.x) * min(1, dt * 2)
            sub.position.y += 280 * dt
            if sub.position.y > -14 {
                state.finishDive(rescued: true)
            }
        }

        if state.snapRequested {
            state.snapRequested = false
            takePhoto()
        }

        // Camera follows the sub
        let maxCamX = max(0, worldHalfWidth - size.width / 2)
        let targetX = min(max(sub.position.x, -maxCamX), maxCamX)
        let ck = min(1, dt * 6)
        cam.position.x += (targetX - cam.position.x) * ck
        cam.position.y += (sub.position.y - cam.position.y) * ck

        let d = depthM

        // Water colour gets darker with depth
        let t = pow(min(1, d / 650), 0.7)
        backgroundColor = UIColor(red: CGFloat(0.10 * (1 - t)),
                                  green: CGFloat(0.58 - 0.55 * t),
                                  blue: CGFloat(0.85 - 0.75 * t),
                                  alpha: 1)

        // Darkness overlay with a hole of light around the sub
        let darkness = CGFloat(0.95 * (1 - exp(-d / 160)))
        mask.alpha = darkness
        mask.isHidden = darkness < 0.01
        mask.position = sub.position
        let targetR = CGFloat(state.lightRadius)
        if abs(mask.radius - targetR) > 0.5 { mask.setRadius(targetR) }

        for r in rays { r.alpha = CGFloat(max(0, 1 - d / 220)) }
        sub.xScale = facing

        // Viewfinder
        viewfinder.isHidden = state.phase != .diving
        if state.phase == .diving {
            let lens = CGFloat(state.lensScale)
            let rect = viewfinderRect()
            viewfinder.position = CGPoint(x: rect.midX, y: rect.midY)
            viewfinder.setScale(lens)
            let locked = !capturable().isEmpty
            vfShape.strokeColor = locked
                ? UIColor(red: 0.4, green: 1, blue: 0.5, alpha: 0.95)
                : UIColor(white: 1, alpha: 0.7)
        }

        updateSpecks(dt)
        updateFish(dt, depth: d)

        bubbleTimer -= dt
        if bubbleTimer <= 0 {
            let moving = hypot(vel.dx, vel.dy) > 20
            bubbleTimer = moving ? 0.12 : 0.9
            spawnBubble(at: CGPoint(x: sub.position.x - facing * 30,
                                    y: sub.position.y + CGFloat.random(in: -6...6)))
        }

        updateHUD(dt, depth: d)
    }

    private func updateHUD(_ dt: CGFloat, depth d: Double) {
        hudTimer += dt
        guard hudTimer >= 0.08 else { return }
        hudTimer = 0
        if abs(state.depth - d) > 0.25 { state.depth = d }
        if state.phase != .docked {
            let o = Double(oxygenLeft)
            if abs(state.oxygen - o) > 0.05 { state.oxygen = o }
            if d > state.deepest { state.deepest = d }
        }
        var warn: String? = nil
        if state.phase == .diving {
            if oxygenLeft < max(12, CGFloat(state.maxOxygen) * 0.2) {
                warn = "⚠️ Low oxygen. Head for the surface!"
            } else if d > state.hullDepth - 20 {
                warn = "⚠️ Hull at its limit. Upgrade to dive deeper."
            }
        }
        if state.warning != warn { state.warning = warn }
    }

    private func beginDive() {
        oxygenLeft = CGFloat(state.maxOxygen)
        hasDived = false
        vel = .zero
        for f in fishNodes {
            f.removeFromParent()
            f.glow?.removeFromParent()
        }
        fishNodes.removeAll()
        for _ in 0..<9 { spawnFish(onscreen: true) }
    }

    // MARK: - Steering

    private func steer(_ dt: CGFloat) {
        let maxSpeed = CGFloat(state.thrusterSpeed)
        var target = CGVector.zero
        if let p = touchPoint {
            let sx = size.width / 2 + (sub.position.x - cam.position.x)
            let sy = size.height / 2 - (sub.position.y - cam.position.y)
            let dx = p.x - sx
            let dy = -(p.y - sy)
            let len = hypot(dx, dy)
            if len > 6 {
                let strength = min(1, len / 110)
                target = CGVector(dx: dx / len * strength * maxSpeed, dy: dy / len * strength * maxSpeed)
            }
        }
        let k = min(1, dt * 3)
        vel.dx += (target.dx - vel.dx) * k
        vel.dy += (target.dy - vel.dy) * k
        sub.position.x += vel.dx * dt
        sub.position.y += vel.dy * dt
        if abs(vel.dx) > 12 { facing = vel.dx > 0 ? 1 : -1 }

        let limitX = worldHalfWidth - 30
        sub.position.x = min(max(sub.position.x, -limitX), limitX)
        if sub.position.y > -12 {
            sub.position.y = -12
            vel.dy = min(vel.dy, 0)
        }
        let limitY = -CGFloat(state.hullDepth) * pxPerM
        if sub.position.y < limitY {
            sub.position.y = limitY
            vel.dy = max(vel.dy, 0)
        }
    }

    // MARK: - Fish

    private func pickSpecies(at depth: Double) -> Species? {
        let c = Species.all.filter { $0.lives(at: depth) }
        guard !c.isEmpty else { return nil }
        let total = c.reduce(0.0) { $0 + $1.tier.spawnWeight }
        var r = Double.random(in: 0..<total)
        for s in c {
            r -= s.tier.spawnWeight
            if r < 0 { return s }
        }
        return c.last
    }

    private func spawnFish(onscreen: Bool) {
        let halfW = size.width / 2
        let halfH = size.height / 2
        var side: CGFloat = Bool.random() ? 1 : -1
        var x: CGFloat
        var y: CGFloat
        if onscreen {
            x = cam.position.x + CGFloat.random(in: -halfW...halfW)
            y = cam.position.y + CGFloat.random(in: -halfH...halfH)
        } else {
            x = cam.position.x + side * (halfW + 90)
            if abs(x) > worldHalfWidth - 40 {
                side = -side
                x = cam.position.x + side * (halfW + 90)
            }
            y = cam.position.y + CGFloat.random(in: -halfH * 1.1...halfH * 1.1)
        }
        x = min(max(x, -worldHalfWidth + 40), worldHalfWidth - 40)
        if y > -40 { y = -40 - CGFloat.random(in: 0...250) }

        let depthAtSpawn = Double(-y / pxPerM)
        guard let species = pickSpecies(at: depthAtSpawn) else { return }
        let heading: CGFloat = onscreen ? (Bool.random() ? 1 : -1) : -side
        let n = Int.random(in: species.group)
        for i in 0..<n {
            let f = Fish(species: species, heading: heading)
            f.position = CGPoint(x: x - heading * CGFloat(i) * CGFloat.random(in: 22...46), y: y)
            f.baseY = min(-30, y + CGFloat.random(in: -35...35))
            fishLayer.addChild(f)
            if let g = f.glow { fxLayer.addChild(g) }
            fishNodes.append(f)
        }
    }

    private func updateFish(_ dt: CGFloat, depth d: Double) {
        spawnTimer -= dt
        if spawnTimer <= 0 {
            spawnTimer = 0.35
            let target = state.phase == .docked ? 8 : max(6, 12 - Int(d / 200))
            if fishNodes.count < target { spawnFish(onscreen: false) }
        }
        var dead: [Fish] = []
        for f in fishNodes {
            f.step(dt: dt, time: time)
            if f.position.x < -worldHalfWidth + 10 && f.heading < 0 {
                f.heading = 1
                f.applyFacing()
            } else if f.position.x > worldHalfWidth - 10 && f.heading > 0 {
                f.heading = -1
                f.applyFacing()
            }
            if abs(f.position.x - sub.position.x) > 1900 || abs(f.position.y - sub.position.y) > 1300 {
                dead.append(f)
            }
        }
        if !dead.isEmpty {
            for f in dead {
                f.removeFromParent()
                f.glow?.removeFromParent()
            }
            fishNodes.removeAll { fish in dead.contains(where: { $0 === fish }) }
        }
    }

    private func updateSpecks(_ dt: CGFloat) {
        let hw = size.width / 2 + 30
        let hh = size.height / 2 + 30
        for s in specks {
            s.position.y -= 5 * dt
            let dx = s.position.x - cam.position.x
            let dy = s.position.y - cam.position.y
            if dx > hw { s.position.x -= 2 * hw } else if dx < -hw { s.position.x += 2 * hw }
            if dy > hh { s.position.y -= 2 * hh } else if dy < -hh { s.position.y += 2 * hh }
            s.alpha = s.position.y < -10 ? 1 : 0
        }
    }

    // MARK: - Photography

    private func viewfinderRect() -> CGRect {
        let lens = CGFloat(state.lensScale)
        let w = 190 * lens
        let h = 130 * lens
        let cx = sub.position.x + facing * (90 + 40 * lens)
        return CGRect(x: cx - w / 2, y: sub.position.y - h / 2, width: w, height: h)
    }

    /// Fish that are inside the frame AND lit by the floodlight, with a 1-3 star quality.
    private func capturable() -> [(fish: Fish, stars: Int)] {
        let rect = viewfinderRect()
        var out: [(fish: Fish, stars: Int)] = []
        for f in fishNodes {
            let pad = f.species.size * 0.25
            guard rect.insetBy(dx: -pad, dy: -pad).contains(f.position) else { continue }
            let d = hypot(f.position.x - sub.position.x, f.position.y - sub.position.y)
            guard d <= mask.radius * 1.05 else { continue }
            let nx = (f.position.x - rect.midX) / (rect.width / 2)
            let ny = (f.position.y - rect.midY) / (rect.height / 2)
            let off = hypot(nx, ny)
            let stars = off < 0.45 ? 3 : (off < 0.9 ? 2 : 1)
            out.append((fish: f, stars: stars))
        }
        return out
    }

    private func takePhoto() {
        guard state.phase == .diving, snapCooldown <= 0 else { return }
        snapCooldown = 0.6
        AudioServicesPlaySystemSound(1108)
        flash.removeAllActions()
        flash.alpha = 0.8
        flash.run(.fadeOut(withDuration: 0.3))

        let shots = capturable()
        if shots.isEmpty {
            state.showToast(icon: "📷", title: "Nothing in frame",
                            subtitle: "Line a lit-up fish up inside the brackets", seconds: 1.6)
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            return
        }

        var added: [(Species, GameState.RecordOutcome)] = []
        var sawFull = false
        for s in shots {
            let sp = s.fish.species
            let o = state.record(sp, stars: s.stars)
            let pos = CGPoint(x: s.fish.position.x, y: s.fish.position.y + sp.size * 0.5)
            switch o.result {
            case .added, .improved:
                let label = o.result == .improved ? "Better shot! +$\(o.gain)" : "+$\(o.gain)  \(starString(o.stars))"
                floatText(label, at: pos, color: sp.tier.uiColor)
                if o.isNew { floatText("NEW SPECIES!", at: CGPoint(x: pos.x, y: pos.y + 24), color: .yellow, size: 15) }
                added.append((sp, o))
            case .duplicate:
                floatText("Already have it", at: pos, color: UIColor(white: 0.8, alpha: 1), size: 14)
            case .full:
                sawFull = true
                floatText("Memory full!", at: pos, color: .red, size: 15)
            }
            // The flash startles fish: they bolt away from the sub.
            s.fish.startled = 1.3
            s.fish.heading = s.fish.position.x >= sub.position.x ? 1 : -1
            s.fish.applyFacing()
        }

        if added.count == 1, let first = added.first {
            let sp = first.0
            let o = first.1
            var line = "\(starString(o.stars))  +$\(o.gain)"
            if o.isNew { line += "  NEW SPECIES: 2x bonus" }
            state.showToast(icon: sp.icon, title: sp.name, subtitle: line)
        } else if added.count > 1 {
            state.showToast(icon: "📸", title: "\(added.count) species recorded",
                            subtitle: added.map { $0.0.name }.joined(separator: ", "))
        } else if sawFull {
            state.showToast(icon: "💾", title: "Memory card full", subtitle: "Surface to sell your photos")
        } else {
            state.showToast(icon: "📷", title: "Already in your collection",
                            subtitle: "Try for a better-centered shot", seconds: 1.8)
        }

        if added.isEmpty {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        } else {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
    }

    // MARK: - Little effects

    private func spawnBubble(at p: CGPoint) {
        let b = SKShapeNode(circleOfRadius: CGFloat.random(in: 1.5...4))
        b.fillColor = UIColor(white: 1, alpha: 0.5)
        b.strokeColor = UIColor(white: 1, alpha: 0.8)
        b.lineWidth = 0.8
        b.position = p
        b.zPosition = 1
        fxLayer.addChild(b)
        let rise = SKAction.moveBy(x: CGFloat.random(in: -10...10),
                                   y: CGFloat.random(in: 50...110), duration: 1.4)
        b.run(.sequence([.group([rise, .fadeOut(withDuration: 1.4)]), .removeFromParent()]))
    }

    private func floatText(_ text: String, at p: CGPoint, color: UIColor, size: CGFloat = 18) {
        let l = SKLabelNode(text: text)
        l.fontName = "AvenirNext-Heavy"
        l.fontSize = size
        l.fontColor = color
        l.position = p
        l.zPosition = 20
        fxLayer.addChild(l)
        let rise = SKAction.moveBy(x: 0, y: 60, duration: 1.4)
        let fade = SKAction.sequence([.wait(forDuration: 0.8), .fadeOut(withDuration: 0.6)])
        l.run(.sequence([.group([rise, fade]), .removeFromParent()]))
    }
}
