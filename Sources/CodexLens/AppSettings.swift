import AppKit
import Combine
import Security
import UniformTypeIdentifiers

struct SoundPreset: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let path: String
}

final class AppSettings: ObservableObject {
    static let presets: [SoundPreset] = [
        SoundPreset(id: "glass", title: "清脆 · 叮", subtitle: "内置声音 · 时长约 0.6 秒", path: "/System/Library/Sounds/Glass.aiff"),
        SoundPreset(id: "ping", title: "柔和 · 叮", subtitle: "内置声音 · 尾音更轻", path: "/System/Library/Sounds/Ping.aiff"),
        SoundPreset(id: "tock", title: "短促 · 嗒", subtitle: "内置声音 · 更短、更克制", path: "/System/Library/Sounds/Tock.aiff"),
        SoundPreset(id: "bottle", title: "清亮 · 水滴", subtitle: "内置声音 · 像气泡浮起", path: "/System/Library/Sounds/Bottle.aiff"),
        SoundPreset(id: "pop", title: "轻弹 · 啵", subtitle: "内置声音 · 轻巧短音", path: "/System/Library/Sounds/Pop.aiff"),
        SoundPreset(id: "hero", title: "悠长 · 号角", subtitle: "内置声音 · 较明显的完成感", path: "/System/Library/Sounds/Hero.aiff"),
        SoundPreset(id: "basso", title: "低沉 · 咚", subtitle: "内置声音 · 厚实稳重", path: "/System/Library/Sounds/Basso.aiff"),
    ]

    private let defaults: UserDefaults
    private var loading = true

    @Published var reminderEnabled: Bool { didSet { store(reminderEnabled, "reminderEnabled") } }
    @Published var soundEnabled: Bool { didSet { store(soundEnabled, "soundEnabled") } }
    @Published var popupEnabled: Bool { didSet { store(popupEnabled, "popupEnabled") } }
    @Published var systemNotificationsEnabled: Bool { didSet { store(systemNotificationsEnabled, "systemNotificationsEnabled") } }
    @Published var soundID: String { didSet { store(soundID, "soundID") } }
    @Published var customSoundPath: String { didSet { store(customSoundPath, "customSoundPath") } }
    @Published var volume: Double { didSet { store(volume, "volume") } }
    @Published var popupDuration: Double { didSet { store(popupDuration, "popupDuration") } }
    @Published var overlaysEnabled: Bool { didSet { store(overlaysEnabled, "overlaysEnabled") } }
    @Published var completedBadgesEnabled: Bool { didSet { store(completedBadgesEnabled, "completedBadgesEnabled") } }
    @Published var liveTimerEnabled: Bool { didSet { store(liveTimerEnabled, "liveTimerEnabled") } }
    @Published var timerPlacement: String { didSet { store(timerPlacement, "timerPlacement") } }
    @Published var timerOffsetX: Double { didSet { store(timerOffsetX, "timerOffsetX") } }
    @Published var timerOffsetY: Double { didSet { store(timerOffsetY, "timerOffsetY") } }
    @Published var hudEnabled: Bool { didSet { store(hudEnabled, "hudEnabled") } }
    @Published var remoteEnabled: Bool { didSet { store(remoteEnabled, "remoteEnabled") } }
    @Published var remoteProvider: String { didSet { store(remoteProvider, "remoteProvider") } }
    @Published var barkURL: String { didSet { storeSecret(barkURL, "barkURL") } }
    @Published var ntfyURL: String { didSet { storeSecret(ntfyURL, "ntfyURL") } }
    @Published var ntfyToken: String { didSet { storeSecret(ntfyToken, "ntfyToken") } }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        reminderEnabled = defaults.object(forKey: "reminderEnabled") as? Bool ?? true
        soundEnabled = defaults.object(forKey: "soundEnabled") as? Bool ?? true
        popupEnabled = defaults.object(forKey: "popupEnabled") as? Bool ?? true
        systemNotificationsEnabled = defaults.object(forKey: "systemNotificationsEnabled") as? Bool ?? true
        soundID = defaults.string(forKey: "soundID") ?? "glass"
        customSoundPath = defaults.string(forKey: "customSoundPath") ?? ""
        volume = defaults.object(forKey: "volume") as? Double ?? 0.65
        popupDuration = defaults.object(forKey: "popupDuration") as? Double ?? 4
        overlaysEnabled = defaults.object(forKey: "overlaysEnabled") as? Bool ?? true
        completedBadgesEnabled = defaults.object(forKey: "completedBadgesEnabled") as? Bool ?? true
        liveTimerEnabled = defaults.object(forKey: "liveTimerEnabled") as? Bool ?? true
        timerPlacement = defaults.string(forKey: "timerPlacement") ?? "inline"
        timerOffsetX = defaults.object(forKey: "timerOffsetX") as? Double ?? 0
        timerOffsetY = defaults.object(forKey: "timerOffsetY") as? Double ?? 0
        hudEnabled = defaults.object(forKey: "hudEnabled") as? Bool ?? true
        remoteEnabled = defaults.object(forKey: "remoteEnabled") as? Bool ?? false
        remoteProvider = defaults.string(forKey: "remoteProvider") ?? "bark"
        barkURL = CredentialStore.read("barkURL") ?? defaults.string(forKey: "barkURL") ?? ""
        ntfyURL = CredentialStore.read("ntfyURL") ?? defaults.string(forKey: "ntfyURL") ?? ""
        ntfyToken = CredentialStore.read("ntfyToken") ?? defaults.string(forKey: "ntfyToken") ?? ""
        loading = false
    }

    var currentSoundURL: URL? {
        if soundID == "custom" {
            guard !customSoundPath.isEmpty else { return nil }
            return URL(fileURLWithPath: customSoundPath)
        }
        return AppSettings.presets.first(where: { $0.id == soundID }).map { URL(fileURLWithPath: $0.path) }
    }

    var currentSoundTitle: String {
        if soundID == "custom" {
            return customSoundPath.isEmpty ? "自定义声音" : URL(fileURLWithPath: customSoundPath).lastPathComponent
        }
        return AppSettings.presets.first(where: { $0.id == soundID })?.title ?? "提示音"
    }

    private func store(_ value: Any, _ key: String) {
        guard !loading else { return }
        defaults.set(value, forKey: key)
    }

    private func storeSecret(_ value: String, _ key: String) {
        guard !loading else { return }
        CredentialStore.write(value, account: key)
        defaults.removeObject(forKey: key)
    }
}

private enum CredentialStore {
    private static let service = "com.supdeme.codexlens.remote"

    static func read(_ account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func write(_ value: String, account: String) {
        let base: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        if value.isEmpty {
            SecItemDelete(base as CFDictionary)
            return
        }
        let data = Data(value.utf8)
        let status = SecItemUpdate(base as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if status == errSecItemNotFound {
            var create = base
            create[kSecValueData as String] = data
            create[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
            SecItemAdd(create as CFDictionary, nil)
        }
    }
}

final class SoundPlayer {
    private var sound: NSSound?

    func play(settings: AppSettings) {
        guard settings.soundEnabled, let url = settings.currentSoundURL, FileManager.default.fileExists(atPath: url.path) else { return }
        sound?.stop()
        guard let next = NSSound(contentsOf: url, byReference: true) else { return }
        next.volume = Float(max(0, min(1, settings.volume)))
        sound = next
        next.play()
    }
}

enum SoundFilePicker {
    static func choose() -> String? {
        let panel = NSOpenPanel()
        panel.title = "选择回答完成提示音"
        panel.prompt = "选择"
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.audio]
        return panel.runModal() == .OK ? panel.url?.path : nil
    }
}
