import SwiftUI
import SpriteKit

// MARK: - App entry

@main
struct OceanExplorerApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .statusBar(hidden: true)
                .preferredColorScheme(.dark)
                .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        }
    }
}

/// Holds the game state and the SpriteKit scene together so they are created exactly once.
final class Game: ObservableObject {
    let state = GameState()
    let scene: GameScene

    init() {
        scene = GameScene(size: CGSize(width: 390, height: 844))
        scene.scaleMode = .resizeFill
        scene.state = state
    }
}

struct ContentView: View {
    @StateObject private var game = Game()

    var body: some View {
        ZStack {
            SpriteView(scene: game.scene)
                .ignoresSafeArea()
            OverlayView(state: game.state)
        }
        .background(Color.black)
    }
}

// MARK: - Overlay (HUD + docked panel)

struct OverlayView: View {
    @ObservedObject var state: GameState
    @State private var showShop = false
    @State private var showDex = false

    var body: some View {
        ZStack {
            VStack(spacing: 8) {
                if state.phase != .docked {
                    TopHUD(state: state)
                        .allowsHitTesting(false)
                }
                if let w = state.warning, state.phase == .diving {
                    Text(w)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.red.opacity(0.75))
                        .clipShape(Capsule())
                        .allowsHitTesting(false)
                }
                if let t = state.toast {
                    ToastCard(toast: t)
                        .transition(.opacity)
                        .allowsHitTesting(false)
                }
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)

            if state.phase == .diving {
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        Button(action: { state.requestSnap() }) {
                            Image(systemName: "camera.fill")
                                .font(.system(size: 32, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 80, height: 80)
                                .background(Circle().fill(Color(red: 0.05, green: 0.45, blue: 0.85)))
                                .overlay(Circle().stroke(Color.white.opacity(0.8), lineWidth: 3))
                                .shadow(radius: 6)
                        }
                    }
                }
                .padding(.trailing, 24)
                .padding(.bottom, 24)
            }

            if state.phase == .docked {
                VStack {
                    Spacer()
                    DockPanel(state: state,
                              openShop: { showShop = true },
                              openDex: { showDex = true })
                }
            }
        }
        .animation(.easeInOut(duration: 0.2), value: state.toast?.id)
        .sheet(isPresented: $showShop) { ShopView(state: state) }
        .sheet(isPresented: $showDex) { FishdexView(state: state) }
    }
}

struct Pill: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 15, weight: .bold, design: .rounded))
            .foregroundColor(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.black.opacity(0.5))
            .clipShape(Capsule())
    }
}

struct OxygenBar: View {
    let fraction: Double
    let label: String

    private var barColor: Color {
        if fraction > 0.5 { return .green }
        if fraction > 0.2 { return .yellow }
        return .red
    }

    var body: some View {
        ZStack(alignment: .leading) {
            Capsule().fill(Color.black.opacity(0.5))
            GeometryReader { geo in
                Capsule()
                    .fill(barColor)
                    .frame(width: max(0, geo.size.width * CGFloat(min(1, max(0, fraction)))))
            }
        }
        .frame(height: 22)
        .overlay(
            Text(label)
                .font(.system(size: 12, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
        )
    }
}

struct TopHUD: View {
    @ObservedObject var state: GameState

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                Pill(text: "⬇️ \(Int(state.depth)) m")
                Spacer()
                Pill(text: "💰 $\(state.money)")
            }
            OxygenBar(fraction: state.oxygen / max(1, state.maxOxygen),
                      label: "O₂  \(Int(state.oxygen.rounded(.up))) s")
            HStack {
                Pill(text: "📷 \(state.hold.count)/\(state.memoryCapacity)  ·  $\(state.holdValue)")
                Spacer()
            }
        }
    }
}

struct ToastCard: View {
    let toast: Toast

    var body: some View {
        HStack(spacing: 10) {
            Text(toast.icon).font(.system(size: 34))
            VStack(alignment: .leading, spacing: 2) {
                Text(toast.title)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                if !toast.subtitle.isEmpty {
                    Text(toast.subtitle)
                        .font(.system(size: 13, design: .rounded))
                        .opacity(0.85)
                }
            }
        }
        .foregroundColor(.white)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.black.opacity(0.7))
        .cornerRadius(14)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.25), lineWidth: 1))
    }
}

// MARK: - Dock panel

struct DockPanel: View {
    @ObservedObject var state: GameState
    let openShop: () -> Void
    let openDex: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text("🚢 Research Vessel")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                Spacer()
                Text("💰 $\(state.money)")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
            }

            if let sale = state.lastSale {
                SaleView(sale: sale)
            } else {
                Text("Drag anywhere to swim toward your finger. Line a lit-up fish up inside the viewfinder and tap the camera. Surface before your air runs out to sell your photos. Deeper means darker water and rarer fish.")
                    .font(.system(size: 13, design: .rounded))
                    .opacity(0.85)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if state.deepest > 0 {
                Text("Deepest dive: \(Int(state.deepest)) m")
                    .font(.system(size: 12, design: .rounded))
                    .opacity(0.7)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            HStack(spacing: 10) {
                Button(action: openShop) { secondaryLabel("🛠 Upgrades") }
                Button(action: openDex) { secondaryLabel("📖 Fishdex") }
            }

            Button(action: { state.startDive() }) {
                Text("DIVE")
                    .font(.system(size: 20, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        LinearGradient(colors: [Color(red: 0.10, green: 0.60, blue: 0.90),
                                                Color(red: 0.0, green: 0.35, blue: 0.75)],
                                       startPoint: .top, endPoint: .bottom)
                    )
                    .cornerRadius(16)
            }
        }
        .foregroundColor(.white)
        .padding(16)
        .background(Color.black.opacity(0.72))
        .cornerRadius(22)
        .frame(maxWidth: 520)
        .padding(12)
    }

    private func secondaryLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 15, weight: .bold, design: .rounded))
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(Color.white.opacity(0.15))
            .cornerRadius(12)
    }
}

struct SaleView: View {
    let sale: SaleSummary

    var body: some View {
        VStack(spacing: 6) {
            if sale.items.isEmpty {
                Text("No photos this dive. Line a fish up in the viewfinder and tap the camera.")
                    .font(.system(size: 13, design: .rounded))
                    .opacity(0.85)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ScrollView {
                    VStack(spacing: 4) {
                        ForEach(sale.items) { item in
                            HStack(spacing: 8) {
                                Text(item.icon)
                                Text(item.name)
                                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                                if item.isNew {
                                    Text("NEW 2x")
                                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 2)
                                        .background(Color.yellow)
                                        .foregroundColor(.black)
                                        .clipShape(Capsule())
                                }
                                Spacer()
                                Text(starString(item.stars))
                                    .font(.system(size: 12))
                                    .foregroundColor(.yellow)
                                Text("$\(item.amount)")
                                    .font(.system(size: 14, weight: .bold, design: .rounded))
                            }
                        }
                    }
                }
                .frame(maxHeight: 130)
                HStack {
                    Text(sale.rescued ? "Rescued: film damaged (half price)" : "Photos sold")
                        .font(.system(size: 12, design: .rounded))
                        .opacity(0.8)
                    Spacer()
                    Text("+$\(sale.total)")
                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                        .foregroundColor(.green)
                }
            }
        }
    }
}

// MARK: - Shop

struct ShopView: View {
    @ObservedObject var state: GameState
    @Environment(\.dismiss) private var dismiss
    @State private var confirmReset = false

    var body: some View {
        NavigationView {
            List {
                Section(header: Text("Balance: $\(state.money)")) {
                    ForEach(Upgrade.allCases) { up in
                        UpgradeRow(state: state, upgrade: up)
                    }
                }
                Section {
                    Button("Reset all progress", role: .destructive) { confirmReset = true }
                }
            }
            .navigationTitle("Upgrades")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .alert("Reset all progress?", isPresented: $confirmReset) {
                Button("Reset", role: .destructive) { state.resetProgress() }
                Button("Cancel", role: .cancel) {}
            }
        }
        .navigationViewStyle(.stack)
    }
}

struct UpgradeRow: View {
    @ObservedObject var state: GameState
    let upgrade: Upgrade

    var body: some View {
        let lvl = state.level(upgrade)
        let maxed = lvl >= upgrade.costs.count
        HStack(spacing: 12) {
            Text(upgrade.icon).font(.system(size: 30))
            VStack(alignment: .leading, spacing: 3) {
                Text(upgrade.title).font(.headline)
                Text(upgrade.blurb).font(.caption).foregroundColor(.secondary)
                if maxed {
                    Text("\(upgrade.describe(upgrade.values[lvl]))  (MAX)")
                        .font(.caption.bold())
                } else {
                    Text("\(upgrade.describe(upgrade.values[lvl]))  ->  \(upgrade.describe(upgrade.values[lvl + 1]))")
                        .font(.caption.bold())
                }
            }
            Spacer()
            if !maxed {
                let cost = upgrade.costs[lvl]
                Button(action: {
                    if state.buy(upgrade) {
                        UINotificationFeedbackGenerator().notificationOccurred(.success)
                    }
                }) {
                    Text("$\(cost)").bold()
                }
                .buttonStyle(.borderedProminent)
                .disabled(state.money < cost)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Fishdex

struct FishdexView: View {
    @ObservedObject var state: GameState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            List {
                Section(header: Text("Discovered \(state.dex.count) of \(Species.all.count)  ·  Deepest dive \(Int(state.deepest)) m")) {
                    ForEach(Species.all) { sp in
                        DexRow(species: sp, entry: state.dex[sp.id])
                    }
                }
            }
            .navigationTitle("Fishdex")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .navigationViewStyle(.stack)
    }
}

struct DexRow: View {
    let species: Species
    let entry: DexEntry?

    var body: some View {
        let known = entry != nil
        HStack(spacing: 12) {
            Text(species.icon)
                .font(.system(size: 34))
                .brightness(known ? 0 : -1)
                .frame(width: 46)
            VStack(alignment: .leading, spacing: 2) {
                Text(known ? species.name : "???").font(.headline)
                Text("\(species.tier.name)  ·  lives around \(Int(species.minDepth))-\(Int(species.maxDepth)) m")
                    .font(.caption)
                    .foregroundColor(species.tier.color)
                if known {
                    Text(species.blurb).font(.caption2).foregroundColor(.secondary)
                }
            }
            Spacer()
            if let e = entry {
                VStack(alignment: .trailing, spacing: 2) {
                    Text(starString(e.bestStars)).foregroundColor(.yellow).font(.caption)
                    Text("sold x\(e.count)").font(.caption2).foregroundColor(.secondary)
                }
            }
        }
        .padding(.vertical, 2)
    }
}
