import AppKit
import SwiftUI

private struct CompletionToastView: View {
    let notice: CompletionNotice
    let onDismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Color(red: 0.40, green: 0.75, blue: 0.60).opacity(0.12))
                Image(systemName: "bell.fill")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Color(red: 0.63, green: 0.90, blue: 0.78))
            }
            .frame(width: 34, height: 34)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Circle().fill(Color(red: 0.49, green: 0.87, blue: 0.71)).frame(width: 5, height: 5)
                    Text("回答已完成")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(Color(red: 0.55, green: 0.87, blue: 0.73))
                }
                Text(notice.threadTitle)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color(red: 0.93, green: 0.96, blue: 0.94))
                    .lineLimit(1)
                    .truncationMode(.tail)
                HStack(spacing: 6) {
                    chip(LensFormat.durationCN(notice.durationMs), color: Color(red: 0.66, green: 0.72, blue: 0.69))
                    chip(LensFormat.cost(notice.costCNY), color: Color(red: 0.63, green: 0.90, blue: 0.78))
                    chip(LensFormat.compactTokens(notice.tokens) + " tokens", color: Color(red: 0.62, green: 0.73, blue: 0.84))
                }
                .padding(.top, 3)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 14)
        .frame(width: 374, alignment: .leading)
        .contentShape(Rectangle())
        .onTapGesture { onDismiss() }
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(red: 0.14, green: 0.18, blue: 0.16))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color(red: 0.52, green: 0.88, blue: 0.72).opacity(0.16), lineWidth: 1))
        )
    }

    private func chip(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .medium, design: .monospaced))
            .foregroundStyle(color)
            .padding(.horizontal, 7)
            .frame(height: 22)
            .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color.white.opacity(0.045)))
    }
}

final class NotificationPresenter {
    private let panel = ToastPanel()
    private var queue: [(CompletionNotice, Double)] = []
    private var showing = false
    private var generation = 0
    private var dismissing = false
    private var monitorTokens: [Any] = []
    private var currentWindow: AXRect?

    func show(_ notice: CompletionNotice, duration: Double, codexWindow: AXRect?) {
        queue.append((notice, duration))
        if !showing { showNext(codexWindow: codexWindow) }
    }

    private func showNext(codexWindow: AXRect?) {
        guard !queue.isEmpty else {
            showing = false
            panel.orderOut(nil)
            return
        }
        showing = true
        generation += 1
        let mine = generation
        dismissing = false
        currentWindow = codexWindow
        let (notice, duration) = queue.removeFirst()
        panel.set(notice, onDismiss: { [weak self] in self?.dismiss(expected: mine, codexWindow: self?.currentWindow) })
        position(codexWindow)
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.22
            panel.animator().alphaValue = 1
        }
        if duration <= 0 {
            installDismissMonitors(generation: mine, codexWindow: codexWindow)
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + max(1.5, duration)) { [weak self] in
                self?.dismiss(expected: mine, codexWindow: codexWindow)
            }
        }
    }

    private func installDismissMonitors(generation mine: Int, codexWindow: AXRect?) {
        removeMonitors()
        let mask: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .keyDown]
        if let global = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: { [weak self] _ in
            DispatchQueue.main.async { self?.dismiss(expected: mine, codexWindow: codexWindow) }
        }) { monitorTokens.append(global) }
        if let local = NSEvent.addLocalMonitorForEvents(matching: mask, handler: { [weak self] event in
            self?.dismiss(expected: mine, codexWindow: codexWindow)
            return event
        }) { monitorTokens.append(local) }
    }

    private func removeMonitors() {
        for token in monitorTokens { NSEvent.removeMonitor(token) }
        monitorTokens.removeAll()
    }

    private func dismiss(expected mine: Int, codexWindow: AXRect? = nil) {
        guard showing, !dismissing, generation == mine else { return }
        dismissing = true
        removeMonitors()
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.24
            self.panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            guard let self, self.generation == mine else { return }
            self.showing = false
            self.dismissing = false
            self.panel.orderOut(nil)
            if !self.queue.isEmpty { self.showNext(codexWindow: codexWindow) }
        })
    }

    private func position(_ codexWindow: AXRect?) {
        guard let screen = NSScreen.screens.first else { return }
        let size = panel.frame.size
        if let w = codexWindow {
            let top = w.maxY - 116 - size.height
            panel.setFrameOrigin(NSPoint(x: w.maxX - 29 - size.width, y: screen.frame.maxY - top - size.height))
        } else {
            let visible = screen.visibleFrame
            panel.setFrameOrigin(NSPoint(x: visible.maxX - size.width - 24, y: visible.minY + 24))
        }
    }
}

private final class ToastPanel: NSPanel {
    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 374, height: 100), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        ignoresMouseEvents = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.statusWindow)) + 1)
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func set(_ notice: CompletionNotice, onDismiss: @escaping () -> Void) {
        let view = NSHostingView(rootView: CompletionToastView(notice: notice, onDismiss: onDismiss))
        view.layoutSubtreeIfNeeded()
        var size = view.fittingSize
        size.width = 374
        size.height = max(94, size.height)
        view.frame = NSRect(origin: .zero, size: size)
        contentView = view
        setContentSize(size)
        setFrame(NSRect(origin: frame.origin, size: size), display: true)
    }
}
