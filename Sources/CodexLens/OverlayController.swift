import AppKit
import CodexLensCore

private final class OverlayTextPanel: NSPanel {
    private let glassLabel = NSTextField(labelWithAttributedString: NSAttributedString(string: ""))
    private let plainLabel = NSTextField(labelWithAttributedString: NSAttributedString(string: ""))
    private lazy var chrome = LensChrome.makeOverlayBackdrop(glassLabel: glassLabel, plainLabel: plainLabel)
    var relativeAX = CGPoint.zero

    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        appearance = NSAppearance(named: .darkAqua)
        ignoresMouseEvents = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        // Stay above the normal Codex window while frontmost, but below Dock, Launchpad and
        // system overlays so a menu-bar companion never floats over system UI.
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        for label in [glassLabel, plainLabel] {
            label.lineBreakMode = .byClipping
            label.maximumNumberOfLines = 1
            label.drawsBackground = false
            label.isBordered = false
            label.isEditable = false
            label.isSelectable = false
            label.isHidden = false
            label.usesSingleLineMode = true
            label.alignment = .center
            label.cell?.wraps = false
            label.cell?.isScrollable = false
            label.cell?.lineBreakMode = .byClipping
        }
        let textShadow = NSShadow()
        textShadow.shadowColor = NSColor.black.withAlphaComponent(0.72)
        textShadow.shadowBlurRadius = 3.5
        textShadow.shadowOffset = NSSize(width: 0, height: -1)
        plainLabel.shadow = textShadow
        contentView = chrome
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func set(_ text: NSAttributedString, size: NSSize, axRect: NSRect, screenMaxY: CGFloat, showsBackdrop: Bool, glassTransparency: Double) {
        let origin = NSPoint(x: axRect.minX, y: screenMaxY - axRect.maxY)
        let target = NSRect(origin: origin, size: size)
        chrome.setShowsBackdrop(showsBackdrop)
        chrome.setGlassTransparency(glassTransparency)
        if isVisible, frame.equalTo(target), glassLabel.attributedStringValue.string == text.string { return }
        glassLabel.attributedStringValue = text
        plainLabel.attributedStringValue = text
        setFrame(target, display: true)
        orderFrontRegardless()
    }
}

final class OverlayController {
    private let timerPanel = OverlayTextPanel()
    private let hudPanel = OverlayTextPanel()
    private var badgePanels: [String: OverlayTextPanel] = [:]
    private var visibleBadgeIDs = Set<String>()
    private let blue = NSColor(srgbRed: 0.67, green: 0.82, blue: 0.98, alpha: 0.96)
    private let quiet = NSColor(srgbRed: 0.93, green: 0.97, blue: 0.96, alpha: 0.96)
    private let separator = NSColor(srgbRed: 0.86, green: 0.92, blue: 0.90, alpha: 0.38)

    func update(snapshot: AXSnapshot?, thread: SessionMonitor.ThreadState?, totals: MoneyTotals, settings: AppSettings, codexIsFrontmost: Bool) {
        guard settings.overlaysEnabled, codexIsFrontmost, let snapshot, let screen = NSScreen.screens.first else {
            hideAll()
            return
        }
        let screenMaxY = screen.frame.maxY
        let accent = ThemePalette(hex: settings.themeHex).nsColor
        let hudLayout: (text: NSAttributedString, size: NSSize, rect: NSRect)? = settings.hudEnabled ? {
            let text = hudText(totals, settings: settings, accent: accent)
            let size = NSSize(width: ceil(text.size().width) + 20, height: 22)
            let rect = NSRect(x: snapshot.window.maxX - 82 - size.width, y: snapshot.window.y + 10, width: size.width, height: size.height)
            return (text, size, rect)
        }() : nil

        // Always stay on one title-bar row. The familiar centered position is kept while there
        // is room; a wider receipt slides left just enough to preserve a fixed gap before today's
        // estimate. This also keeps transparent text-only mode readable without a second line.
        let placeFixedCapsule: (NSRect) -> NSRect = { preferred in
            var candidate = preferred
            if let hud = hudLayout {
                let maxOriginX = hud.rect.minX - 12 - candidate.width
                if candidate.maxX + 12 > hud.rect.minX {
                    candidate.origin.x = max(snapshot.window.x + 24, maxOriginX)
                }
            } else {
                candidate.origin.x = max(snapshot.window.x + 24, min(candidate.origin.x, snapshot.window.maxX - 24 - candidate.width))
            }
            return candidate
        }

        // Live elapsed timer, drawn as quiet metadata immediately after the native status.
        // Fixed mode belongs to the active turn, not to a transient status widget. Codex briefly
        // removes “正在思考” while replacing it with a command button (and vice versa); requiring
        // that node here made the fixed timer orderOut/orderFront on every transition and flash.
        let status = snapshot.liveStatus
        let canShowTimer = settings.liveTimerEnabled
            && thread?.activeTurn?.startedAt != nil
            && (settings.timerPlacement == "fixed" || status != nil)
        if canShowTimer, let turn = thread?.activeTurn, let started = turn.startedAt {
            let seconds = Int(Date().timeIntervalSince(started))
            let text = NSMutableAttributedString(
                string: "已用时 ",
                attributes: [.font: NSFont.systemFont(ofSize: 11, weight: .medium), .foregroundColor: quiet.withAlphaComponent(0.92)]
            )
            text.append(NSAttributedString(
                string: LensFormat.elapsed(seconds),
                attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 11.25, weight: .semibold), .foregroundColor: accent.withAlphaComponent(0.96)]
            ))
            let size = NSSize(width: ceil(text.size().width) + 30, height: 22)
            // A fixed inline origin avoids horizontal jumping when Codex swaps the short
            // “正在思考” label for a wider “正在执行 N 条命令” button. Users can choose
            // the second-line placement or fine-tune either preset in Settings.
            let baseX: CGFloat
            let baseY: CGFloat
            if settings.timerPlacement == "fixed" {
                // Keep the capsule center fixed at maxX - 450. A running timer and a wider
                // completed receipt (cost + tokens + duration) then grow around the same center
                // instead of drifting toward the today-estimate capsule on the right.
                baseX = snapshot.window.maxX - 450 - size.width / 2
                baseY = snapshot.window.y + 10
            } else if let status, settings.timerPlacement == "below" {
                baseX = status.x + 24
                baseY = status.maxY + 2
            } else if let status {
                baseX = status.x + 172
                baseY = status.midY - size.height / 2 + 2
            } else {
                // Defensive fallback; canShowTimer only permits this branch in fixed mode.
                baseX = snapshot.window.x + 620
                baseY = snapshot.window.maxY - 178
            }
            let preferredRect = NSRect(
                x: baseX + CGFloat(settings.timerOffsetX),
                y: baseY + CGFloat(settings.timerOffsetY),
                width: size.width,
                height: size.height
            )
            let rect = settings.timerPlacement == "fixed" ? placeFixedCapsule(preferredRect) : preferredRect
            timerPanel.relativeAX = CGPoint(x: rect.minX - snapshot.window.x, y: rect.minY - snapshot.window.y)
            timerPanel.set(text, size: size, axRect: rect, screenMaxY: screenMaxY, showsBackdrop: settings.overlayGlassBackgroundEnabled, glassTransparency: settings.glassTransparency)
        } else if thread?.activeTurn == nil, settings.completedBadgesEnabled,
                  let turn = thread?.completedTurns.last, turn.costCNY > 0 || turn.usage.total > 0 {
            // The native transcript virtualizes long conversations, so footer anchors are not
            // guaranteed to exist. Keep a guaranteed, window-fixed end-of-turn receipt instead:
            // it appears when the turn finishes and remains until the next turn begins.
            let text = NSMutableAttributedString(
                string: "上一轮 ",
                attributes: [.font: NSFont.systemFont(ofSize: 11, weight: .medium), .foregroundColor: quiet.withAlphaComponent(0.92)]
            )
            text.append(NSAttributedString(string: LensFormat.cost(turn.costCNY, unit: settings.costUnit), attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .medium), .foregroundColor: accent]))
            text.append(NSAttributedString(string: "  ·  ", attributes: [.font: NSFont.systemFont(ofSize: 10), .foregroundColor: separator]))
            text.append(NSAttributedString(string: LensFormat.tokens(turn.usage.total, style: settings.tokenUnit) + " tokens", attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .regular), .foregroundColor: blue]))
            if let duration = turn.durationMs, duration > 0 {
                text.append(NSAttributedString(string: "  ·  ", attributes: [.font: NSFont.systemFont(ofSize: 10), .foregroundColor: separator]))
                text.append(NSAttributedString(string: "用时 ", attributes: [.font: NSFont.systemFont(ofSize: 11, weight: .medium), .foregroundColor: quiet.withAlphaComponent(0.82)]))
                text.append(NSAttributedString(string: LensFormat.duration(duration, style: settings.durationStyle), attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .semibold), .foregroundColor: quiet.withAlphaComponent(0.96)]))
            }
            let size = NSSize(width: ceil(text.size().width) + 30, height: 22)
            let preferredRect = NSRect(x: snapshot.window.maxX - 450 - size.width / 2 + CGFloat(settings.timerOffsetX), y: snapshot.window.y + 10 + CGFloat(settings.timerOffsetY), width: size.width, height: size.height)
            let rect = placeFixedCapsule(preferredRect)
            timerPanel.relativeAX = CGPoint(x: rect.minX - snapshot.window.x, y: rect.minY - snapshot.window.y)
            timerPanel.set(text, size: size, axRect: rect, screenMaxY: screenMaxY, showsBackdrop: settings.overlayGlassBackgroundEnabled, glassTransparency: settings.glassTransparency)
        } else {
            timerPanel.orderOut(nil)
        }

        // Completed-response badges, fitted after the native timestamp.
        visibleBadgeIDs.removeAll(keepingCapacity: true)
        if settings.completedBadgesEnabled, let thread {
            let completed = thread.completedTurns
            var used = Set<String>()
            var lastIndex = -1
            for footer in snapshot.footers {
                let candidates = completed.enumerated().filter { index, turn in
                    guard !used.contains(turn.id), let end = turn.completedAt else { return false }
                    return LensFormat.clock(end) == footer.time
                }
                let picked = candidates.first(where: { $0.offset > lastIndex }) ?? candidates.first
                guard let picked else { continue }
                let turn = picked.element
                used.insert(turn.id)
                lastIndex = picked.offset
                visibleBadgeIDs.insert(turn.id)
                let panel = badgePanels[turn.id] ?? {
                    let p = OverlayTextPanel()
                    badgePanels[turn.id] = p
                    return p
                }()
                let text = badgeText(cost: turn.costCNY, tokens: turn.usage.total, settings: settings, accent: accent)
                let size = NSSize(width: ceil(text.size().width) + 24, height: 22)
                let rect = NSRect(x: footer.afterTimeX + 10, y: footer.midY - size.height / 2, width: size.width, height: size.height)
                panel.relativeAX = CGPoint(x: rect.minX - snapshot.window.x, y: rect.minY - snapshot.window.y)
                panel.set(text, size: size, axRect: rect, screenMaxY: screenMaxY, showsBackdrop: settings.overlayGlassBackgroundEnabled, glassTransparency: settings.glassTransparency)
            }
        }
        for (id, panel) in badgePanels where !visibleBadgeIDs.contains(id) {
            panel.orderOut(nil)
        }

        // A quiet account strip in the otherwise empty right side of the toolbar.
        if let hud = hudLayout {
            hudPanel.relativeAX = CGPoint(x: hud.rect.minX - snapshot.window.x, y: hud.rect.minY - snapshot.window.y)
            hudPanel.set(hud.text, size: hud.size, axRect: hud.rect, screenMaxY: screenMaxY, showsBackdrop: settings.overlayGlassBackgroundEnabled, glassTransparency: settings.glassTransparency)
        } else {
            hudPanel.orderOut(nil)
        }
    }

    func hideAll() {
        timerPanel.orderOut(nil)
        hudPanel.orderOut(nil)
        for panel in badgePanels.values { panel.orderOut(nil) }
        visibleBadgeIDs.removeAll()
    }

    /// Called at display rate while Codex is being dragged. AX snapshots are intentionally slow
    /// because they walk the whole UI tree; CGWindow bounds update at compositor speed instead.
    func reposition(to window: AXRect) {
        guard let screen = NSScreen.screens.first else { return }
        let panels = [timerPanel, hudPanel] + Array(badgePanels.values)
        for panel in panels {
            let axX = window.x + panel.relativeAX.x
            let axY = window.y + panel.relativeAX.y
            let size = panel.frame.size
            panel.setFrameOrigin(NSPoint(x: axX, y: screen.frame.maxY - axY - size.height))
        }
    }

    private func badgeText(cost: Double, tokens: Int, settings: AppSettings, accent: NSColor) -> NSAttributedString {
        let output = NSMutableAttributedString()
        output.append(NSAttributedString(string: LensFormat.cost(cost, unit: settings.costUnit), attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .medium), .foregroundColor: accent]))
        output.append(NSAttributedString(string: "  ·  ", attributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: separator]))
        output.append(NSAttributedString(string: LensFormat.tokens(tokens, style: settings.tokenUnit) + " tokens", attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 11.25, weight: .regular), .foregroundColor: blue]))
        return output
    }

    private func hudText(_ totals: MoneyTotals, settings: AppSettings, accent: NSColor) -> NSAttributedString {
        let output = NSMutableAttributedString()
        output.append(NSAttributedString(string: "今日估算  ", attributes: [.font: NSFont.systemFont(ofSize: 10.5, weight: .medium), .foregroundColor: quiet.withAlphaComponent(0.92)]))
        output.append(NSAttributedString(string: LensFormat.cost(totals.costCNY, unit: settings.costUnit), attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .medium), .foregroundColor: accent]))
        output.append(NSAttributedString(string: "  ·  ", attributes: [.font: NSFont.systemFont(ofSize: 10), .foregroundColor: separator]))
        output.append(NSAttributedString(string: LensFormat.tokens(totals.tokens, style: settings.tokenUnit) + " tokens", attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 10.75, weight: .regular), .foregroundColor: blue.withAlphaComponent(0.82)]))
        return output
    }
}
