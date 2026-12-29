import AppKit
import CodexLensCore
import SwiftUI

final class AppStatus: ObservableObject {
    @Published var accessibilityTrusted = false
    @Published var codexRunning = false
    @Published var today = MoneyTotals()
    @Published var message = ""
}

private extension Color {
    static let lensInk = Color(red: 0.93, green: 0.95, blue: 0.94)
    static let lensMuted = Color(red: 0.52, green: 0.57, blue: 0.55)
    static let lensGreen = Color(red: 0.56, green: 0.87, blue: 0.72)
    static let lensBlue = Color(red: 0.61, green: 0.72, blue: 0.84)
    static let lensPanel = Color(red: 0.12, green: 0.135, blue: 0.127)
    static let lensCard = Color.white.opacity(0.032)
}

struct LensSettingsView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var status: AppStatus
    let onAccessibility: () -> Void
    let onResetAccessibility: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 13) {
                header
                if !status.accessibilityTrusted { permissionBanner }
                overview
                displayCard
                focusNotice
                footer
            }
            .padding(24)
        }
        .background(Color.lensPanel)
        .frame(minWidth: 650, idealWidth: 650, minHeight: 710, idealHeight: 710)
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.lensGreen.opacity(0.12))
                Image(systemName: "timer").font(.system(size: 19, weight: .medium)).foregroundStyle(Color.lensGreen)
            }.frame(width: 42, height: 42)
            VStack(alignment: .leading, spacing: 3) {
                Text("Codex Lens").font(.system(size: 20, weight: .semibold)).foregroundStyle(Color.lensInk)
                Text("专注实时用时、每轮费用与 token").font(.system(size: 11.5)).foregroundStyle(Color.lensMuted)
            }
            Spacer()
            HStack(spacing: 6) {
                Circle().fill(status.codexRunning ? Color.lensGreen : Color.gray).frame(width: 6, height: 6)
                Text(status.codexRunning ? "Codex 已运行" : "等待 Codex")
                    .font(.system(size: 10.5, weight: .medium)).foregroundStyle(Color.lensMuted)
            }
        }
    }

    private var permissionBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "accessibility").font(.system(size: 16)).foregroundStyle(Color.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text("还需要辅助功能权限").font(.system(size: 12, weight: .semibold)).foregroundStyle(Color.lensInk)
                Text("授权后可定位 Codex 窗口，使用固定计时、状态跟随与费用标注。").font(.system(size: 10.5)).foregroundStyle(Color.lensMuted)
            }
            Spacer()
            Button("打开系统设置", action: onAccessibility).buttonStyle(.borderedProminent).tint(Color.lensGreen.opacity(0.72)).foregroundStyle(Color.black.opacity(0.8))
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.orange.opacity(0.07)))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.orange.opacity(0.18), lineWidth: 1))
    }

    private var overview: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("本机今日估算").font(.system(size: 10.5)).foregroundStyle(Color.lensMuted)
                HStack(alignment: .firstTextBaseline, spacing: 9) {
                    Text(LensFormat.cost(status.today.costCNY)).font(.system(size: 25, weight: .semibold, design: .monospaced)).foregroundStyle(Color.lensInk)
                    Text(LensFormat.compactTokens(status.today.tokens) + " tokens").font(.system(size: 11.5, weight: .medium, design: .monospaced)).foregroundStyle(Color.lensBlue)
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 3) {
                Text("DeepSeek Flash／Pro 峰谷价估算").font(.system(size: 10.5)).foregroundStyle(Color.lensMuted)
                Text("只读本机会话日志，不上传对话内容").font(.system(size: 10)).foregroundStyle(Color.lensMuted.opacity(0.75))
            }
        }
        .padding(14)
        .background(cardBackground)
    }

    private var displayCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionTitle("聊天界面显示", subtitle: "以置顶薄层贴在原生控件旁边，不修改 Codex 应用本身")
            toggleRow("启用界面叠加显示", detail: "关闭后不绘制计时、结果条与今日估算", isOn: $settings.overlaysEnabled)
            divider
            toggleRow("实时用时", detail: "本轮运行期间持续显示已经等待多久", isOn: $settings.liveTimerEnabled).disabled(!settings.overlaysEnabled)
            if settings.liveTimerEnabled && settings.overlaysEnabled {
                VStack(alignment: .leading, spacing: 9) {
                    HStack {
                        Text("显示位置").font(.system(size: 11)).foregroundStyle(Color.lensMuted)
                        Spacer()
                        Picker("", selection: $settings.timerPlacement) {
                            Text("固定位置").tag("fixed")
                            Text("状态右侧").tag("inline")
                            Text("状态下方").tag("below")
                        }.labelsHidden().pickerStyle(.segmented).frame(width: 300)
                    }
                    HStack(spacing: 9) {
                        Text("左右微调").font(.system(size: 10.5)).foregroundStyle(Color.lensMuted).frame(width: 52, alignment: .leading)
                        Slider(value: $settings.timerOffsetX, in: -120...160, step: 1).tint(Color(red: 0.40, green: 0.73, blue: 0.59))
                        Text(String(format: "%+.0f pt", settings.timerOffsetX)).font(.system(size: 10, design: .monospaced)).foregroundStyle(Color.lensMuted).frame(width: 55, alignment: .trailing)
                    }
                    HStack(spacing: 9) {
                        Text("上下微调").font(.system(size: 10.5)).foregroundStyle(Color.lensMuted).frame(width: 52, alignment: .leading)
                        Slider(value: $settings.timerOffsetY, in: -30...50, step: 1).tint(Color(red: 0.40, green: 0.73, blue: 0.59))
                        Text(String(format: "%+.0f pt", settings.timerOffsetY)).font(.system(size: 10, design: .monospaced)).foregroundStyle(Color.lensMuted).frame(width: 55, alignment: .trailing)
                    }
                    Text("推荐“固定位置”：只跟随 Codex 窗口，不跟随状态文字；切换思考和运行命令时位置完全不动。")
                        .font(.system(size: 9.5)).foregroundStyle(Color.lensMuted.opacity(0.82))
                }
                .padding(.leading, 43).padding(.trailing, 14).padding(.bottom, 12)
            }
            divider
            toggleRow("每轮结束显示价格与 token", detail: "结束后固定在标题栏显示上一轮结果，下一轮开始自动切回计时", isOn: $settings.completedBadgesEnabled).disabled(!settings.overlaysEnabled)
            divider
            toggleRow("今日估算条", detail: "显示在 Codex 标题栏右侧，汇总本机今天的估算花费", isOn: $settings.hudEnabled).disabled(!settings.overlaysEnabled)
        }
        .background(cardBackground)
        .opacity(settings.overlaysEnabled ? 1 : 0.76)
    }

    private var focusNotice: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "scope").font(.system(size: 15, weight: .medium)).foregroundStyle(Color.lensGreen)
            VStack(alignment: .leading, spacing: 3) {
                Text("主应用只负责时间与费用").font(.system(size: 12, weight: .semibold)).foregroundStyle(Color.lensInk)
                Text("声音、弹窗、系统通知和手机／Apple Watch 推送由同仓库独立的 Codex Lens Notify 提供；主应用不会启动它。")
                    .font(.system(size: 10.5)).foregroundStyle(Color.lensMuted).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.lensGreen.opacity(0.045)))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.lensGreen.opacity(0.12), lineWidth: 1))
    }

    private var footer: some View {
        HStack {
            Text(status.message.isEmpty ? "权限状态：\(status.accessibilityTrusted ? "已授权" : "未授权") · 设置自动保存" : status.message)
                .font(.system(size: 10.5)).foregroundStyle(Color.lensMuted)
            Spacer()
            if !status.accessibilityTrusted {
                Button("重置旧授权", action: onResetAccessibility).buttonStyle(.plain).font(.system(size: 10.5, weight: .medium)).foregroundStyle(Color.orange.opacity(0.9))
            }
            Button("重新检测权限", action: onAccessibility).buttonStyle(.plain).font(.system(size: 10.5, weight: .medium)).foregroundStyle(Color.lensGreen)
        }.padding(.horizontal, 2).padding(.top, 2)
    }

    private func sectionTitle(_ title: String, subtitle: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.lensInk)
            Text(subtitle).font(.system(size: 10.5)).foregroundStyle(Color.lensMuted)
            Spacer()
        }.padding(.horizontal, 14).padding(.top, 13).padding(.bottom, 9)
    }

    private func toggleRow(_ title: String, detail: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 12, weight: .medium)).foregroundStyle(Color.lensInk)
                Text(detail).font(.system(size: 10)).foregroundStyle(Color.lensMuted)
            }
            Spacer()
            Toggle("", isOn: isOn).labelsHidden().toggleStyle(.switch).tint(Color(red: 0.25, green: 0.61, blue: 0.46))
        }.padding(.horizontal, 14).padding(.vertical, 10)
    }

    private var divider: some View { Rectangle().fill(Color.white.opacity(0.055)).frame(height: 1).padding(.leading, 14) }
    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 15, style: .continuous).fill(Color.lensCard)
            .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(Color.white.opacity(0.07), lineWidth: 1))
    }
}

final class SettingsWindowController: NSWindowController, NSWindowDelegate {
    private let settings: AppSettings
    private let status: AppStatus
    private let onAccessibility: () -> Void
    private let onResetAccessibility: () -> Void

    init(settings: AppSettings, status: AppStatus, onAccessibility: @escaping () -> Void, onResetAccessibility: @escaping () -> Void) {
        self.settings = settings
        self.status = status
        self.onAccessibility = onAccessibility
        self.onResetAccessibility = onResetAccessibility
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 650, height: 710), styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView], backing: .buffered, defer: false)
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.backgroundColor = NSColor(red: 0.118, green: 0.129, blue: 0.122, alpha: 1)
        window.isMovableByWindowBackground = true
        window.center()
        super.init(window: window)
        window.delegate = self
        window.contentView = NSHostingView(rootView: LensSettingsView(settings: settings, status: status, onAccessibility: onAccessibility, onResetAccessibility: onResetAccessibility))
    }

    required init?(coder: NSCoder) { nil }

    func present() {
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
