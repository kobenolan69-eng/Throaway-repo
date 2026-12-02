import SwiftUI
import UIKit

// MARK: - Upgrades

enum Upgrade: String, CaseIterable, Identifiable {
    case oxygen, hull, thrusters, light, memory, lens

    var id: String { rawValue }

    var title: String {
        switch self {
        case .oxygen: return "Oxygen Tank"
        case .hull: return "Reinforced Hull"
        case .thrusters: return "Thrusters"
        case .light: return "Floodlight"
        case .memory: return "Memory Card"
        case .lens: return "Wide Lens"
        }
    }

    var icon: String {
        switch self {
        case .oxygen: return "🫧"
        case .hull: return "🛡️"
        case .thrusters: return "🚀"
        case .light: return "🔦"
        case .memory: return "💾"
        case .lens: return "🔭"
        }
    }

    var blurb: String {
        switch self {
        case .oxygen: return "More air means a longer dive."
        case .hull: return "How deep the bathysphere can safely go."
        case .thrusters: return "Swim faster."
        case .light: return "See (and photograph) farther in the dark."
        case .memory: return "How many different species you can hold per dive."
        case .lens: return "A bigger viewfinder frame catches more fish."
        }
    }

    var values: [Double] {
        switch self {
        case .oxygen: return [90, 130, 180, 240, 320, 420]
        case .hull: return [150, 350, 650, 1000, 1400, 1700]
        case .thrusters: return [100, 130, 160, 195, 235]
        case .light: return [170, 220, 280, 350, 440]
        case .memory: return [4, 6, 9, 13, 18]
        case .lens: return [1.0, 1.3, 1.6, 2.0]
        }
    }

    /// Cost to buy level i+1 (so count is values.count - 1).
    var costs: [Int] {
        switch self {
        case .oxygen: return [150, 500, 1500, 4000, 10000]
        case .hull: return [200, 800, 2500, 7000, 16000]
        case .thrusters: return [120, 400, 1200, 3500]
        case .light: return [100, 400, 1200, 3000]
        case .memory: return [100, 400, 1300, 3500]
        case .lens: return [250, 1000, 3000]
        }
    }

    func describe(_ v: Double) -> String {
        switch self {
        case .oxygen: return "\(Int(v)) s of air"
        case .hull: return "\(Int(v)) m rating"
        case .thrusters: return "\(Int(v / 10)) m/s"
        case .light: return "\(Int(v / 10)) m beam"
        case .memory: return "\(Int(v)) species"
        case .lens: return String(format: "%.1fx frame", v)
        }
    }
}

// MARK: - Small models

struct DexEntry: Codable {
    var count: Int
    var bestStars: Int
}

struct HoldEntry {
    let stars: Int
    let value: Int
}

struct SaleItem: Identifiable {
    let id = UUID()
    let name: String
    let icon: String
    let stars: Int
    let amount: Int
    let isNew: Bool
}

struct SaleSummary {
    let items: [SaleItem]
    let total: Int
    let rescued: Bool
}

struct Toast: Identifiable {
    let id = UUID()
    let icon: String
    let title: String
    let subtitle: String
}

struct SaveData: Codable {
    var money: Int
    var levels: [String: Int]
    var dex: [String: DexEntry]
    var deepest: Double
}

func starString(_ n: Int) -> String {
    String(repeating: "★", count: n) + String(repeating: "☆", count: max(0, 3 - n))
}

// MARK: - Game state

final class GameState: ObservableObject {
    enum Phase { case docked, diving, rescue }
    enum RecordResult { case added, improved, duplicate, full }

    struct RecordOutcome {
        let result: RecordResult
        let stars: Int
        let gain: Int
        let isNew: Bool
    }

    @Published var phase: Phase = .docked
    @Published var money: Int = 0
    @Published var levels: [String: Int] = [:]
    @Published var dex: [String: DexEntry] = [:]
    @Published var hold: [String: HoldEntry] = [:]
    @Published var depth: Double = 0
    @Published var oxygen: Double = 90
    @Published var deepest: Double = 0
    @Published var lastSale: SaleSummary?
    @Published var toast: Toast?
    @Published var warning: String?

    /// Set by the camera button, consumed by the scene.
    var snapRequested = false

    private static let saveKey = "oceanexplorer.save.v1"

    init() {
        if let data = UserDefaults.standard.data(forKey: GameState.saveKey),
           let s = try? JSONDecoder().decode(SaveData.self, from: data) {
            money = s.money
            levels = s.levels
            dex = s.dex
            deepest = s.deepest
        }
        oxygen = maxOxygen
    }

    // MARK: Derived stats

    func level(_ u: Upgrade) -> Int { min(levels[u.rawValue] ?? 0, u.values.count - 1) }
    func value(_ u: Upgrade) -> Double { u.values[level(u)] }

    var maxOxygen: Double { value(.oxygen) }
    var hullDepth: Double { value(.hull) }
    var thrusterSpeed: Double { value(.thrusters) }
    var lightRadius: Double { value(.light) }
    var memoryCapacity: Int { Int(value(.memory)) }
    var lensScale: Double { value(.lens) }
    var holdValue: Int { hold.values.reduce(0) { $0 + $1.value } }

    // MARK: Actions

    func requestSnap() {
        snapRequested = true
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    func startDive() {
        lastSale = nil
        hold = [:]
        depth = 0
        oxygen = maxOxygen
        warning = nil
        phase = .diving
    }

    func record(_ sp: Species, stars: Int) -> RecordOutcome {
        let mults: [Double] = [0.5, 1.0, 1.5]
        let mult = mults[max(0, min(2, stars - 1))]
        let value = Int((Double(sp.value) * mult).rounded())
        let isNew = dex[sp.id] == nil

        if let old = hold[sp.id] {
            if value > old.value {
                hold[sp.id] = HoldEntry(stars: stars, value: value)
                return RecordOutcome(result: .improved, stars: stars, gain: value - old.value, isNew: isNew)
            }
            return RecordOutcome(result: .duplicate, stars: stars, gain: 0, isNew: isNew)
        }
        if hold.count >= memoryCapacity {
            return RecordOutcome(result: .full, stars: stars, gain: 0, isNew: isNew)
        }
        hold[sp.id] = HoldEntry(stars: stars, value: value)
        return RecordOutcome(result: .added, stars: stars, gain: value, isNew: isNew)
    }

    func finishDive(rescued: Bool) {
        var items: [SaleItem] = []
        var total = 0
        for (id, entry) in hold {
            guard let sp = Species.byID[id] else { continue }
            let isNew = dex[id] == nil
            var amount = Double(entry.value)
            if isNew { amount *= 2 }          // first-ever photo of a species pays double
            if rescued { amount *= 0.5 }      // water-damaged film
            let a = Int(amount.rounded())
            total += a
            items.append(SaleItem(name: sp.name, icon: sp.icon, stars: entry.stars, amount: a, isNew: isNew))
            var d = dex[id] ?? DexEntry(count: 0, bestStars: 0)
            d.count += 1
            d.bestStars = max(d.bestStars, entry.stars)
            dex[id] = d
        }
        items.sort { $0.amount > $1.amount }
        money += total
        hold = [:]
        depth = 0
        warning = nil
        lastSale = SaleSummary(items: items, total: total, rescued: rescued)
        phase = .docked
        save()
    }

    @discardableResult
    func buy(_ u: Upgrade) -> Bool {
        let lvl = level(u)
        guard lvl < u.costs.count else { return false }
        let cost = u.costs[lvl]
        guard money >= cost else { return false }
        money -= cost
        levels[u.rawValue] = lvl + 1
        save()
        return true
    }

    func resetProgress() {
        money = 0
        levels = [:]
        dex = [:]
        hold = [:]
        deepest = 0
        lastSale = nil
        phase = .docked
        oxygen = maxOxygen
        save()
    }

    func showToast(icon: String, title: String, subtitle: String = "", seconds: Double = 2.4) {
        let t = Toast(icon: icon, title: title, subtitle: subtitle)
        toast = t
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in
            if self?.toast?.id == t.id { self?.toast = nil }
        }
    }

    private func save() {
        let s = SaveData(money: money, levels: levels, dex: dex, deepest: deepest)
        if let d = try? JSONEncoder().encode(s) {
            UserDefaults.standard.set(d, forKey: GameState.saveKey)
        }
    }
}
