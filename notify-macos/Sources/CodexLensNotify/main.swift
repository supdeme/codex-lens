import AppKit
import CodexLensCore

final class NotifyDelegate: NSObject, NSApplicationDelegate {
    let settings = AppSettings()
    let sound = SoundPlayer()
    let presenter = NotificationPresenter()
    let system = SystemNotifier()
    let remote = RemoteNotifier()
    var monitor: SessionMonitor!
    var item: NSStatusItem!
    var timer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        monitor = SessionMonitor()
        monitor.onCompletion = { [weak self] notice in self?.completed(notice) }
        system.requestAuthorization()
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "bell.badge", accessibilityDescription: "Codex Lens Notify")
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Codex Lens Notify · 独立提醒服务", action: nil, keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "声音：\(settings.soundEnabled ? "开" : "关")", action: #selector(toggleSound), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "系统通知：\(settings.systemNotificationsEnabled ? "开" : "关")", action: #selector(toggleSystem), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "应用内卡片：\(settings.popupEnabled ? "开" : "关")", action: #selector(togglePopup), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "退出", action: #selector(quit), keyEquivalent: "q"))
        for x in menu.items where x.action != nil { x.target = self }
        item.menu = menu
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in self?.monitor.refresh() }
    }

    func completed(_ notice: CompletionNotice) {
        guard settings.reminderEnabled else { return }
        if settings.soundEnabled { sound.play(settings: settings) }
        if settings.systemNotificationsEnabled { system.send(notice) }
        if settings.popupEnabled { presenter.show(notice, duration: settings.popupDuration, codexWindow: nil) }
        if settings.remoteEnabled { remote.send(notice, configuration: PhonePushConfiguration(settings: settings)) { _ in } }
    }

    @objc func toggleSound() { settings.soundEnabled.toggle() }
    @objc func toggleSystem() { settings.systemNotificationsEnabled.toggle() }
    @objc func togglePopup() { settings.popupEnabled.toggle() }
    @objc func quit() { NSApp.terminate(nil) }
}

let app = NSApplication.shared
let delegate = NotifyDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
