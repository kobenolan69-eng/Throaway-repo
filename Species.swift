import SwiftUI
import UIKit

enum Tier: Int, CaseIterable {
    case common, uncommon, rare, epic, legendary

    var name: String {
        switch self {
        case .common: return "Common"
        case .uncommon: return "Uncommon"
        case .rare: return "Rare"
        case .epic: return "Epic"
        case .legendary: return "Legendary"
        }
    }

    var rgb: (r: Double, g: Double, b: Double) {
        switch self {
        case .common: return (0.75, 0.80, 0.85)
        case .uncommon: return (0.35, 0.85, 0.45)
        case .rare: return (0.30, 0.60, 1.00)
        case .epic: return (0.75, 0.40, 1.00)
        case .legendary: return (1.00, 0.75, 0.20)
        }
    }

    var color: Color { Color(red: rgb.r, green: rgb.g, blue: rgb.b) }
    var uiColor: UIColor { UIColor(red: CGFloat(rgb.r), green: CGFloat(rgb.g), blue: CGFloat(rgb.b), alpha: 1) }

    /// How often this tier shows up compared with others at the same depth.
    var spawnWeight: Double {
        switch self {
        case .common: return 10
        case .uncommon: return 5
        case .rare: return 2
        case .epic: return 0.8
        case .legendary: return 0.12
        }
    }
}

enum Facing { case left, right, neutral }
enum Behavior { case swimmer, drifter }
enum FishArt { case emoji(String), angler, lantern }

struct Species: Identifiable {
    let id: String
    let name: String
    let icon: String
    let art: FishArt
    let faces: Facing          // which way the emoji looks by default (flip here if a fish swims backwards)
    let tier: Tier
    let value: Int             // base photo value in $
    let minDepth: Double       // metres
    let maxDepth: Double
    let speed: CGFloat
    let size: CGFloat
    let behavior: Behavior
    let glows: Bool
    let group: ClosedRange<Int>
    let blurb: String

    init(_ id: String, _ name: String, icon: String, art: FishArt, faces: Facing = .neutral,
         tier: Tier, value: Int, depth: ClosedRange<Double>, speed: CGFloat, size: CGFloat,
         behavior: Behavior = .swimmer, glows: Bool = false, group: ClosedRange<Int> = 1...1,
         blurb: String) {
        self.id = id
        self.name = name
        self.icon = icon
        self.art = art
        self.faces = faces
        self.tier = tier
        self.value = value
        self.minDepth = depth.lowerBound
        self.maxDepth = depth.upperBound
        self.speed = speed
        self.size = size
        self.behavior = behavior
        self.glows = glows
        self.group = group
        self.blurb = blurb
    }

    func lives(at depth: Double) -> Bool { depth >= minDepth && depth <= maxDepth }
}

extension Species {
    static let all: [Species] = [
        // Sunlight zone
        Species("minnow", "Silver Minnow", icon: "🐟", art: .emoji("🐟"), faces: .left,
                tier: .common, value: 10, depth: 0...150, speed: 70, size: 30, group: 3...6,
                blurb: "Flickers around in silvery schools near the surface."),
        Species("clownfish", "Clownfish", icon: "🐠", art: .emoji("🐠"), faces: .left,
                tier: .common, value: 18, depth: 0...120, speed: 55, size: 32, group: 1...3,
                blurb: "Bright, bold, and never far from the sunlight."),
        Species("shrimp", "Glass Shrimp", icon: "🦐", art: .emoji("🦐"), faces: .right,
                tier: .common, value: 24, depth: 30...320, speed: 40, size: 26, group: 2...4,
                blurb: "Nearly see-through. Easy to miss."),
        Species("turtle", "Green Sea Turtle", icon: "🐢", art: .emoji("🐢"), faces: .right,
                tier: .uncommon, value: 55, depth: 10...220, speed: 35, size: 48,
                blurb: "Calm, ancient, and in no hurry at all."),
        Species("puffer", "Pufferfish", icon: "🐡", art: .emoji("🐡"), faces: .left,
                tier: .uncommon, value: 48, depth: 20...260, speed: 45, size: 40,
                blurb: "Looks adorable. Do not make it angry."),
        Species("dolphin", "Bottlenose Dolphin", icon: "🐬", art: .emoji("🐬"), faces: .left,
                tier: .uncommon, value: 75, depth: 10...180, speed: 130, size: 60,
                blurb: "Fast, curious, and a little camera shy."),
        // Twilight zone
        Species("moonjelly", "Moon Jelly", icon: "🪼", art: .emoji("🪼"),
                tier: .uncommon, value: 90, depth: 60...520, speed: 22, size: 42, behavior: .drifter,
                blurb: "Drifts wherever the current takes it."),
        Species("reefshark", "Reef Shark", icon: "🦈", art: .emoji("🦈"), faces: .left,
                tier: .rare, value: 150, depth: 90...420, speed: 100, size: 66,
                blurb: "Patrols the twilight zone like it owns the place."),
        Species("lobster", "Spiny Lobster", icon: "🦞", art: .emoji("🦞"),
                tier: .rare, value: 180, depth: 150...500, speed: 28, size: 38,
                blurb: "Armored, grumpy, and surprisingly hard to find."),
        Species("lantern", "Lanternfish", icon: "💡", art: .lantern, faces: .right,
                tier: .rare, value: 200, depth: 200...800, speed: 80, size: 38, glows: true, group: 3...6,
                blurb: "Tiny living lights that flash in the dark."),
        Species("squid", "Humboldt Squid", icon: "🦑", art: .emoji("🦑"),
                tier: .rare, value: 240, depth: 300...900, speed: 70, size: 54,
                blurb: "A fast hunter of the deep."),
        Species("sperm", "Sperm Whale", icon: "🐋", art: .emoji("🐋"), faces: .left,
                tier: .epic, value: 480, depth: 250...800, speed: 28, size: 130,
                blurb: "A gentle giant. Back up to fit it in the frame!"),
        // Midnight zone
        Species("dumbo", "Dumbo Octopus", icon: "🐙", art: .emoji("🐙"),
                tier: .epic, value: 420, depth: 450...1100, speed: 24, size: 46, behavior: .drifter,
                blurb: "Flaps its ear-like fins through the black water."),
        Species("angler", "Anglerfish", icon: "🎣", art: .angler, faces: .right,
                tier: .epic, value: 650, depth: 600...1400, speed: 30, size: 72, glows: true,
                blurb: "Follow the little light... if you dare."),
        Species("oarfish", "Oarfish", icon: "🐍", art: .emoji("🐍"), faces: .right,
                tier: .epic, value: 800, depth: 700...1500, speed: 50, size: 72,
                blurb: "The real-life \"sea serpent\" of old sailor stories."),
        // The abyss
        Species("colossal", "Colossal Squid", icon: "🦑", art: .emoji("🦑"),
                tier: .legendary, value: 1800, depth: 900...1600, speed: 24, size: 150, behavior: .drifter, glows: true,
                blurb: "The biggest eyes in the ocean. They are looking at you."),
        Species("kraken", "The Kraken", icon: "🐙", art: .emoji("🐙"),
                tier: .legendary, value: 3500, depth: 1100...1700, speed: 18, size: 190, behavior: .drifter, glows: true,
                blurb: "Sailors swore it was only a story."),
        Species("leviathan", "Abyssal Leviathan", icon: "🐉", art: .emoji("🐉"), faces: .right,
                tier: .legendary, value: 8000, depth: 1350...1700, speed: 26, size: 200, glows: true,
                blurb: "Nobody has ever proven it exists. Until now?")
    ]

    static let byID: [String: Species] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
}
