import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = AppSettings()
    private let status = AppStatus()
    private let soundPlayer = SoundPlayer()
    private let presenter = NotificationPresenter()
    private let remoteNotifier = RemoteNotifier()
    private let systemNotifier = SystemNotifier()
    private let overlays = OverlayController()
    private var monitor: SessionMonitor!
    private var statusItem: NSStatusItem!
    private var settingsController: SettingsWindowController?
    private var timer: Timer?
    private var latestSnapshot: AXSnapshot?
    private var lastTrusted = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        monitor = SessionMonitor()
        monitor.onChange = { [weak self] in
            guard let self else { return }
            self.status.today = self.monitor.totalsForToday()
        }
        monitor.onCompletion = { [weak self] notice in
            self?.handleCompletion(notice)
        }
        status.today = monitor.totalsForToday()
        setupStatusItem()
        refreshPermission()
        if settings.reminderEnabled && settings.systemNotificationsEnabled {
            systemNotifier.requestAuthorization { [weak self] granted in
                if !granted { self?.status.message = "macOS 通知未获允许；可在系统设置 → 通知 → Codex Lens 中打开" }
                self?.refreshNotificationStatus()
            }
        }
        if !status.accessibilityTrusted && ProcessInfo.processInfo.environment["CODEX_LENS_HEADLESS"] != "1" {
            AXBridge.requestPermission()
        }
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in self?.tick() }
        if let timer { RunLoop.main.add(timer, forMode: .common) }
        if ProcessInfo.processInfo.environment["CODEX_LENS_HEADLESS"] != "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in self?.showSettings() }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        timer?.invalidate()
        overlays.hideAll()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "timer", accessibilityDescription: "Codex Lens")
            button.image?.isTemplate = true
            button.toolTip = "Codex Lens"
        }
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "打开 Codex Lens…", action: #selector(showSettings), keyEquivalent: ","))
        menu.addItem(.separator())
        let connection = NSMenuItem(title: "等待 Codex", action: nil, keyEquivalent: "")
        connection.tag = 101
        menu.addItem(connection)
        let permission = NSMenuItem(title: "辅助功能：检查中", action: nil, keyEquivalent: "")
        permission.tag = 102
        menu.addItem(permission)
        menu.addItem(NSMenuItem(title: "检查权限…", action: #selector(accessibilityAction), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "退出 Codex Lens", action: #selector(quit), keyEquivalent: "q"))
        for item in menu.items where item.action != nil { item.target = self }
        statusItem.menu = menu
    }

    private func codexApplication() -> NSRunningApplication? {
        NSRunningApplication.runningApplications(withBundleIdentifier: "com.openai.codex").first
    }

    private func tick() {
        monitor.refresh()
        status.today = monitor.totalsForToday()
        guard let codex = codexApplication(), !codex.isTerminated else {
            status.codexRunning = false
            overlays.hideAll()
            updateMenu(codexRunning: false)
            return
        }
        status.codexRunning = true
        refreshPermission()
        let snapshot = AXBridge.snapshot(pid: codex.processIdentifier)
        latestSnapshot = snapshot
        let thread = monitor.thread(matchingAXTitle: snapshot?.title)
        let frontmost = NSWorkspace.shared.frontmostApplication?.bundleIdentifier == "com.openai.codex"
        overlays.update(snapshot: snapshot, thread: thread, totals: status.today, settings: settings, codexIsFrontmost: frontmost)
        updateMenu(codexRunning: true)
    }

    private func updateMenu(codexRunning: Bool) {
        if let item = statusItem.menu?.item(withTag: 101) { item.title = codexRunning ? "Codex 已连接" : "等待 Codex" }
        if let item = statusItem.menu?.item(withTag: 102) { item.title = status.accessibilityTrusted ? "辅助功能：已授权" : "辅助功能：未授权" }
    }

    private func refreshPermission() {
        let now = AXBridge.isTrusted
        status.accessibilityTrusted = now
        if now && !lastTrusted { status.message = "已取得权限，界面叠加已启用" }
        lastTrusted = now
    }

    private func refreshNotificationStatus() {
        systemNotifier.authorizationStatus { [weak self] value in self?.status.notificationStatus = value }
    }

    private func handleCompletion(_ notice: CompletionNotice) {
        status.today = monitor.totalsForToday()
        guard settings.reminderEnabled else { return }
        if settings.soundEnabled { soundPlayer.play(settings: settings) }
        let codexForeground = NSWorkspace.shared.frontmostApplication?.bundleIdentifier == "com.openai.codex"
        if settings.popupEnabled && (codexForeground || !settings.systemNotificationsEnabled) {
            // Re-read once so positions are fresh even if the completion landed between timer ticks.
            if let codex = codexApplication(), let snap = AXBridge.snapshot(pid: codex.processIdentifier) { latestSnapshot = snap }
            presenter.show(notice, duration: settings.popupDuration, codexWindow: latestSnapshot?.window)
        }
        if settings.systemNotificationsEnabled && (!codexForeground || !settings.popupEnabled) {
            systemNotifier.send(notice)
        }
        if settings.remoteEnabled {
            status.message = "正在推送到手机…"
            remoteNotifier.send(notice, configuration: PhonePushConfiguration(settings: settings)) { [weak self] result in
                guard let self else { return }
                switch result {
                case .success: self.status.message = "已推送到手机，Apple Watch 将按系统设置震动"
                case .failure(let error): self.status.message = "手机推送失败：\(error.localizedDescription)"
                }
            }
        }
    }

    @objc private func showSettings() {
        if settingsController == nil {
            settingsController = SettingsWindowController(
                settings: settings,
                status: status,
                onPreview: { [weak self] in guard let self else { return }; self.soundPlayer.play(settings: self.settings) },
                onChoose: { [weak self] in
                    guard let self, let path = SoundFilePicker.choose() else { return }
                    self.settings.soundID = "custom"
                    self.settings.customSoundPath = path
                },
                onAccessibility: { [weak self] in self?.accessibilityAction() },
                onTestRemote: { [weak self] in self?.testRemotePush() },
                onResetAccessibility: { [weak self] in self?.resetStaleAccessibility() },
                onNotificationSettings: { [weak self] in self?.openNotificationSettings() }
            )
        }
        refreshPermission()
        refreshNotificationStatus()
        settingsController?.present()
    }

    @objc private func accessibilityAction() {
        refreshPermission()
        if status.accessibilityTrusted {
            status.message = "辅助功能权限正常"
            return
        }
        AXBridge.requestPermission()
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func quit() { NSApp.terminate(nil) }

    private func resetStaleAccessibility() {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/tccutil")
        process.arguments = ["reset", "Accessibility", "com.supdeme.codexlens"]
        do {
            try process.run(); process.waitUntilExit()
            status.message = "已清除旧签名授权。请重新打开 Codex Lens，在辅助功能中重新打开它"
            AXBridge.requestPermission()
            refreshPermission()
        } catch { status.message = "无法重置权限：\(error.localizedDescription)" }
    }

    private func openNotificationSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
        refreshNotificationStatus()
    }

    private func testRemotePush() {
        status.message = "正在发送测试推送…"
        remoteNotifier.sendTest(configuration: PhonePushConfiguration(settings: settings)) { [weak self] result in
            guard let self else { return }
            switch result {
            case .success: self.status.message = "测试推送已发送，请查看手机和 Apple Watch"
            case .failure(let error): self.status.message = "测试失败：\(error.localizedDescription)"
            }
        }
    }
}
