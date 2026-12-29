import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = AppSettings()
    private let status = AppStatus()
    private let soundPlayer = SoundPlayer()
    private let presenter = NotificationPresenter()
    private let remoteNotifier = RemoteNotifier()
    private let systemNotifier = SystemNotifier()
    // v0.2 focuses on elapsed time and cost. Alert delivery is reserved for the separate
    // notification companion and stays dormant in this build.
    private let backgroundAlertsEnabled = false
    private let overlays = OverlayController()
    private var monitor: SessionMonitor!
    private var statusItem: NSStatusItem!
    private var settingsController: SettingsWindowController?
    private var timer: Timer?
    private var dragMonitors: [Any] = []
    private var latestSnapshot: AXSnapshot?
    private var cachedSnapshot: AXSnapshot?
    private var axScanInFlight = false
    private var needsAXScan = false
    private var lastDragFollow = 0.0
    private var lastTrusted = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        monitor = SessionMonitor()
        monitor.onChange = { [weak self] in
            guard let self else { return }
            self.updateToday(self.monitor.totalsForToday())
        }
        monitor.onCompletion = { [weak self] notice in
            self?.handleCompletion(notice)
        }
        updateToday(monitor.totalsForToday())
        setupStatusItem()
        // Fixed-mode timing uses log-backed active turns plus cheap compositor bounds. Other
        // placements need Chromium's Accessibility tree from the start.
        needsAXScan = settings.timerPlacement != "fixed"
        refreshPermission()
        if backgroundAlertsEnabled && settings.reminderEnabled && settings.systemNotificationsEnabled {
            systemNotifier.requestAuthorization { [weak self] granted in
                if !granted { self?.status.message = "macOS 通知未获允许；可在系统设置 → 通知 → Codex Lens 中打开" }
                self?.refreshNotificationStatus()
            }
        }
        if !status.accessibilityTrusted && ProcessInfo.processInfo.environment["CODEX_LENS_HEADLESS"] != "1" {
            AXBridge.requestPermission()
        }
        // Once per second is enough for a seconds-resolution timer and avoids repeatedly walking
        // Chromium's large Accessibility tree. The displayed elapsed value is still computed from
        // the log's exact start timestamp on every refresh.
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in self?.tick() }
        if let timer { RunLoop.main.add(timer, forMode: .common) }
        installDragMonitors()
        if ProcessInfo.processInfo.environment["CODEX_LENS_HEADLESS"] != "1", !UserDefaults.standard.bool(forKey: "didShowSettingsV1") {
            UserDefaults.standard.set(true, forKey: "didShowSettingsV1")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in self?.showSettings() }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        timer?.invalidate()
        for token in dragMonitors { NSEvent.removeMonitor(token) }
        dragMonitors.removeAll()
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
        updateToday(monitor.totalsForToday())
        guard let codex = codexApplication(), !codex.isTerminated else {
            if status.codexRunning { status.codexRunning = false }
            overlays.hideAll()
            updateMenu(codexRunning: false)
            return
        }
        if !status.codexRunning { status.codexRunning = true }
        refreshPermission()
        // Whole-tree AX scans are expensive on long transcripts. Fixed-mode timing only needs the
        // active turn and compositor window frame; rescan initially, after scrolling/clicking and
        // after a turn completes, then reuse and translate the cached tree.
        if settings.timerPlacement != "fixed" { needsAXScan = true }
        if needsAXScan && !axScanInFlight {
            needsAXScan = false
            axScanInFlight = true
            // Chromium's AX implementation is dramatically slower when queried from a background
            // queue (one scan can monopolize a core for seconds). Keep this rare event-driven scan
            // on the main thread like Apple's other UI queries; it finishes quickly and then idles.
            let fresh = AXBridge.snapshot(pid: codex.processIdentifier)
            axScanInFlight = false
            if let fresh {
                cachedSnapshot = fresh
                latestSnapshot = fresh
            }
        }
        let window = codexWindowRect(pid: codex.processIdentifier)
        let snapshot: AXSnapshot?
        if let window {
            snapshot = cachedSnapshot.map { translated($0, to: window) } ?? AXSnapshot(window: window, title: nil, liveStatus: nil, liveStatusText: nil, footers: [])
        } else {
            snapshot = cachedSnapshot
        }
        let thread = monitor.thread(matchingAXTitle: snapshot?.title)
        let frontmost = NSWorkspace.shared.frontmostApplication?.bundleIdentifier == "com.openai.codex"
        overlays.update(snapshot: snapshot, thread: thread, totals: status.today, settings: settings, codexIsFrontmost: frontmost)
        updateMenu(codexRunning: true)
    }

    private func updateMenu(codexRunning: Bool) {
        if let item = statusItem.menu?.item(withTag: 101) { item.title = codexRunning ? "Codex 已连接" : "等待 Codex" }
        if let item = statusItem.menu?.item(withTag: 102) { item.title = status.accessibilityTrusted ? "辅助功能：已授权" : "辅助功能：未授权" }
    }

    private func codexWindowRect(pid: pid_t) -> AXRect? {
        guard let codex = codexApplication(), !codex.isTerminated,
              codex.processIdentifier == pid,
              let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return nil }
        var best: AXRect?
        for entry in info {
            guard (entry[kCGWindowOwnerPID as String] as? Int) == Int(codex.processIdentifier),
                  (entry[kCGWindowLayer as String] as? Int) == 0,
                  let raw = entry[kCGWindowBounds as String] as? [String: Any],
                  let bounds = CGRect(dictionaryRepresentation: raw as CFDictionary), bounds.width >= 640, bounds.height >= 440 else { continue }
            let rect = AXRect(x: bounds.minX, y: bounds.minY, width: bounds.width, height: bounds.height)
            if best == nil || rect.area > best!.area { best = rect }
        }
        return best
    }

    private func translated(_ snap: AXSnapshot, to window: AXRect) -> AXSnapshot {
        let dx = window.x - snap.window.x
        let dy = window.y - snap.window.y
        return AXSnapshot(
            window: window,
            title: snap.title,
            liveStatus: snap.liveStatus.map { AXRect(x: $0.x + dx, y: $0.y + dy, width: $0.width, height: $0.height) },
            liveStatusText: snap.liveStatusText,
            footers: snap.footers.map { AXFooterAnchor(time: $0.time, afterTimeX: $0.afterTimeX + dx, midY: $0.midY + dy, height: $0.height) }
        )
    }

    private func followWindowAtDisplayRate() {
        guard let codex = codexApplication(), let rect = codexWindowRect(pid: codex.processIdentifier) else { return }
        overlays.reposition(to: rect)
    }

    private func installDragMonitors() {
        let masks: [NSEvent.EventTypeMask] = [.leftMouseDown, .leftMouseDragged, .leftMouseUp, .scrollWheel]
        for mask in masks {
            if let token = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: { [weak self] event in
                // Mouse-drag events already arrive at input rate. Repositioning from this callback
                // costs nothing while idle and follows the compositor window much faster than AX.
                if event.type == .leftMouseDragged || event.type == .scrollWheel {
                    let now = ProcessInfo.processInfo.systemUptime
                    guard let self, now - self.lastDragFollow >= 1.0 / 30.0 else { return }
                    self.lastDragFollow = now
                }
                self?.followWindowAtDisplayRate()
                if event.type == .leftMouseUp || event.type == .scrollWheel { self?.needsAXScan = true }
            }) { dragMonitors.append(token) }
        }
    }

    private func refreshPermission() {
        let now = AXBridge.isTrusted
        if status.accessibilityTrusted != now { status.accessibilityTrusted = now }
        if now && !lastTrusted { status.message = "已取得权限，界面叠加已启用" }
        lastTrusted = now
    }

    private func updateToday(_ totals: MoneyTotals) {
        guard status.today.tokens != totals.tokens || abs(status.today.costCNY - totals.costCNY) > 0.00000001 else { return }
        status.today = totals
    }

    private func refreshNotificationStatus() {
        systemNotifier.authorizationStatus { [weak self] value in self?.status.notificationStatus = value }
    }

    private func handleCompletion(_ notice: CompletionNotice) {
        needsAXScan = true
        updateToday(monitor.totalsForToday())
        guard backgroundAlertsEnabled else { return }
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
