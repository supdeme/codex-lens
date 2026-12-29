import Combine
import CodexLensCore
import Foundation

/// The main app only persists presentation choices for the live timer and cost receipt.
/// Notification preferences remain in UserDefaults for the independent Notify tool and are
/// deliberately not read here, so cold launch never touches Keychain or notification services.
final class AppSettings: ObservableObject {
    private let defaults: UserDefaults
    private var loading = true

    @Published var overlaysEnabled: Bool { didSet { store(overlaysEnabled, "overlaysEnabled") } }
    @Published var overlayGlassBackgroundEnabled: Bool { didSet { store(overlayGlassBackgroundEnabled, "overlayGlassBackgroundEnabled") } }
    @Published var completedBadgesEnabled: Bool { didSet { store(completedBadgesEnabled, "completedBadgesEnabled") } }
    @Published var liveTimerEnabled: Bool { didSet { store(liveTimerEnabled, "liveTimerEnabled") } }
    @Published var timerPlacement: String { didSet { store(timerPlacement, "timerPlacement") } }
    @Published var timerOffsetX: Double { didSet { store(timerOffsetX, "timerOffsetX") } }
    @Published var timerOffsetY: Double { didSet { store(timerOffsetY, "timerOffsetY") } }
    @Published var hudEnabled: Bool { didSet { store(hudEnabled, "hudEnabled") } }
    @Published var tokenUnit: TokenUnitStyle { didSet { store(tokenUnit.rawValue, "tokenUnit") } }
    @Published var costUnit: CostUnitStyle { didSet { store(costUnit.rawValue, "costUnit") } }
    @Published var durationStyle: DurationDisplayStyle { didSet { store(durationStyle.rawValue, "durationStyle") } }
    @Published var themeHex: String { didSet { store(themeHex, "themeHex") } }
    @Published var glassTransparency: Double { didSet { store(min(max(glassTransparency, 0), 1), "glassTransparency") } }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        overlaysEnabled = defaults.object(forKey: "overlaysEnabled") as? Bool ?? true
        overlayGlassBackgroundEnabled = defaults.object(forKey: "overlayGlassBackgroundEnabled") as? Bool ?? true
        completedBadgesEnabled = defaults.object(forKey: "completedBadgesEnabled") as? Bool ?? true
        liveTimerEnabled = defaults.object(forKey: "liveTimerEnabled") as? Bool ?? true
        timerPlacement = defaults.string(forKey: "timerPlacement") ?? "fixed"
        timerOffsetX = defaults.object(forKey: "timerOffsetX") as? Double ?? 0
        timerOffsetY = defaults.object(forKey: "timerOffsetY") as? Double ?? 0
        hudEnabled = defaults.object(forKey: "hudEnabled") as? Bool ?? true
        tokenUnit = TokenUnitStyle(rawValue: defaults.string(forKey: "tokenUnit") ?? "") ?? .compact
        costUnit = CostUnitStyle(rawValue: defaults.string(forKey: "costUnit") ?? "") ?? .symbol
        durationStyle = DurationDisplayStyle(rawValue: defaults.string(forKey: "durationStyle") ?? "") ?? .chinese
        themeHex = defaults.string(forKey: "themeHex") ?? ThemePalette.mint.hex
        glassTransparency = defaults.object(forKey: "glassTransparency") as? Double ?? 0.35
        loading = false
    }

    private func store(_ value: Any, _ key: String) {
        guard !loading else { return }
        defaults.set(value, forKey: key)
    }
}
