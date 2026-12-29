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
    static let lensInk = Color(red: 0.95, green: 0.98, blue: 0.97)
    static let lensMuted = Color(red: 0.66, green: 0.73, blue: 0.71)
    static let lensGreen = Color(red: 0.55, green: 0.94, blue: 0.76)
    static let lensBlue = Color(red: 0.67, green: 0.82, blue: 0.98)
    static let lensTeal = Color(red: 0.24, green: 0.72, blue: 0.64)
}

private struct LensAmbientBackdrop: View {
    var body: some View {
        ZStack {
            Color(red: 0.035, green: 0.065, blue: 0.060).opacity(0.30)
            RadialGradient(
                colors: [Color.lensTeal.opacity(0.24), .clear],
                center: .topLeading,
                startRadius: 20,
                endRadius: 390
            )
            RadialGradient(
                colors: [Color(red: 0.20, green: 0.36, blue: 0.62).opacity(0.16), .clear],
                center: .bottomTrailing,
                startRadius: 10,
                endRadius: 420
            )
        }
        .ignoresSafeArea()
    }
}

struct LensSettingsView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var status: AppStatus
    let onAccessibility: () -> Void
    let onResetAccessibility: () -> Void

    private let placementSegmentWidth: CGFloat = 96
    private let placementSegmentSpacing: CGFloat = 3

    var body: some View {
        ZStack {
            LensAmbientBackdrop()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    if !status.accessibilityTrusted { permissionBanner }
                    overview
                    displayCard
                    focusNotice
                    footer
                }
                .padding(24)
            }
            .scrollIndicators(.hidden)
        }
        .frame(minWidth: 650, idealWidth: 650, minHeight: 710, idealHeight: 710)
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        HStack(spacing: 13) {
            ZStack {
                Image(systemName: "timer")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Color.lensGreen)
            }
            .frame(width: 46, height: 46)
            .lensGlassSurface(cornerRadius: 15, tint: Color.lensGreen.opacity(0.14), interactive: true)

            VStack(alignment: .leading, spacing: 3) {
                Text("Codex Lens")
                    .font(.system(size: 21, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.lensInk)
                Text("专注实时用时、每轮费用与 token")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(Color.lensMuted)
            }
            Spacer()
            HStack(spacing: 6) {
                Circle()
                    .fill(status.codexRunning ? Color.lensGreen : Color.gray)
                    .frame(width: 6, height: 6)
                    .shadow(color: status.codexRunning ? Color.lensGreen.opacity(0.55) : .clear, radius: 4)
                Text(status.codexRunning ? "Codex 已运行" : "等待 Codex")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(Color.lensMuted)
            }
            .padding(.horizontal, 11)
            .frame(height: 28)
            .lensGlassSurface(cornerRadius: 14, tint: Color.white.opacity(0.02))
        }
        .padding(.horizontal, 2)
    }

    private var permissionBanner: some View {
        HStack(spacing: 11) {
            Image(systemName: "accessibility")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Color.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text("还需要辅助功能权限")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.lensInk)
                Text("授权后可定位 Codex 窗口，使用固定计时、状态跟随与费用标注。")
                    .font(.system(size: 10.5))
                    .foregroundStyle(Color.lensMuted)
            }
            Spacer()
            Button("打开系统设置", action: onAccessibility)
                .font(.system(size: 11, weight: .semibold))
                .lensGlassButton(prominent: true)
        }
        .padding(14)
        .lensGlassSurface(cornerRadius: 20, tint: Color.orange.opacity(0.08))
    }

    private var overview: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 5) {
                Label("本机今日估算", systemImage: "chart.line.uptrend.xyaxis")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(Color.lensMuted)
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(LensFormat.cost(status.today.costCNY))
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Color.lensInk)
                    Text(LensFormat.compactTokens(status.today.tokens) + " tokens")
                        .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Color.lensBlue)
                        .padding(.horizontal, 8)
                        .frame(height: 24)
                        .lensGlassSurface(cornerRadius: 12, tint: Color.lensBlue.opacity(0.08))
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text("DeepSeek Flash／Pro 峰谷价估算")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(Color.lensMuted)
                Text("只读本机会话日志，不上传对话内容")
                    .font(.system(size: 10))
                    .foregroundStyle(Color.lensMuted.opacity(0.78))
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .lensGlassSurface(cornerRadius: 24, tint: Color.lensGreen.opacity(0.055))
    }

    private var displayCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionTitle("聊天界面显示", subtitle: "以置顶玻璃薄层贴在原生控件旁边，不修改 Codex 应用本身")
            toggleRow("启用界面叠加显示", detail: "关闭后不绘制计时、结果条与今日估算", isOn: $settings.overlaysEnabled)
            divider
            toggleRow("实时用时", detail: "本轮运行期间持续显示已经等待多久", isOn: $settings.liveTimerEnabled)
                .disabled(!settings.overlaysEnabled)
            if settings.liveTimerEnabled && settings.overlaysEnabled {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("显示位置")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Color.lensMuted)
                        Spacer()
                        placementControl
                    }
                    offsetRow(title: "左右微调", value: $settings.timerOffsetX, range: -120...160)
                    offsetRow(title: "上下微调", value: $settings.timerOffsetY, range: -30...50)
                    Text("推荐“固定位置”：只跟随 Codex 窗口，不跟随状态文字；切换思考和运行命令时位置完全不动。")
                        .font(.system(size: 9.5))
                        .foregroundStyle(Color.lensMuted.opacity(0.84))
                }
                .padding(.leading, 43)
                .padding(.trailing, 14)
                .padding(.bottom, 13)
            }
            divider
            toggleRow("每轮结束显示价格与 token", detail: "结束后固定在标题栏显示上一轮结果，下一轮开始自动切回计时", isOn: $settings.completedBadgesEnabled)
                .disabled(!settings.overlaysEnabled)
            divider
            toggleRow("今日估算条", detail: "显示在 Codex 标题栏右侧，汇总本机今天的估算花费", isOn: $settings.hudEnabled)
                .disabled(!settings.overlaysEnabled)
        }
        .lensGlassSurface(cornerRadius: 24, tint: Color.white.opacity(0.012))
        .opacity(settings.overlaysEnabled ? 1 : 0.76)
    }

    private var focusNotice: some View {
        HStack(alignment: .top, spacing: 11) {
            Image(systemName: "scope")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color.lensGreen)
                .frame(width: 26, height: 26)
                .lensGlassSurface(cornerRadius: 9, tint: Color.lensGreen.opacity(0.10))
            VStack(alignment: .leading, spacing: 3) {
                Text("主应用只负责时间与费用")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.lensInk)
                Text("声音、弹窗、系统通知和手机／Apple Watch 推送由同仓库独立的 Codex Lens Notify 提供；主应用不会启动它。")
                    .font(.system(size: 10.5))
                    .foregroundStyle(Color.lensMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
        }
        .padding(15)
        .lensGlassSurface(cornerRadius: 22, tint: Color.lensGreen.opacity(0.06))
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Text(footerStatus)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(Color.lensMuted)
            Spacer()
            if !status.accessibilityTrusted {
                Button("重置旧授权", action: onResetAccessibility)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(Color.orange.opacity(0.94))
                    .lensGlassButton()
            }
            Button("重新检测权限", action: onAccessibility)
                .font(.system(size: 10.5, weight: .semibold))
                .lensGlassButton()
        }
        .padding(.horizontal, 2)
        .padding(.top, 2)
    }

    private var footerStatus: String {
        if !status.message.isEmpty { return status.message }
        return "权限状态：\(status.accessibilityTrusted ? "已授权" : "未授权") · 设置自动保存"
    }

    private var placementControl: some View {
        ZStack(alignment: .leading) {
            placementSelectionIndicator
                .frame(width: placementSegmentWidth, height: 28)
                .offset(x: CGFloat(placementIndex) * (placementSegmentWidth + placementSegmentSpacing))

            HStack(spacing: placementSegmentSpacing) {
                placementButton("固定位置", value: "fixed")
                placementButton("状态右侧", value: "inline")
                placementButton("状态下方", value: "below")
            }
        }
        .padding(3)
        .frame(width: 300, height: 34)
        .background {
            Capsule().fill(Color.black.opacity(0.22))
        }
        .overlay {
            Capsule().stroke(Color.white.opacity(0.10), lineWidth: 0.8)
        }
        .animation(
            .spring(response: 0.42, dampingFraction: 0.80, blendDuration: 0.16),
            value: placementIndex
        )
    }

    private var placementIndex: Int {
        switch settings.timerPlacement {
        case "inline": return 1
        case "below": return 2
        default: return 0
        }
    }

    private func placementButton(_ title: String, value: String) -> some View {
        let selected = settings.timerPlacement == value
        return Button { settings.timerPlacement = value } label: {
            Text(title)
                .font(.system(size: 11, weight: selected ? .semibold : .medium))
                .foregroundStyle(selected ? Color.white : Color.lensMuted)
                .frame(width: placementSegmentWidth, height: 28)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var placementSelectionIndicator: some View {
        // One fixed-geometry indicator is animated by offset beneath all labels. This avoids
        // cross-branch matched geometry jumps and keeps selected text above the glass.
        Capsule()
            .fill(
                LinearGradient(
                    colors: [
                        Color(red: 0.20, green: 0.68, blue: 0.59).opacity(0.94),
                        Color(red: 0.17, green: 0.57, blue: 0.51).opacity(0.90),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay {
                Capsule().fill(
                    LinearGradient(
                        colors: [.white.opacity(0.26), .clear, .black.opacity(0.10)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            }
            .overlay {
                Capsule().stroke(
                    LinearGradient(
                        colors: [.white.opacity(0.62), .white.opacity(0.12)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.9
                )
            }
            .shadow(color: Color(red: 0.10, green: 0.42, blue: 0.36).opacity(0.48), radius: 8, y: 3)
    }

    private func offsetRow(title: String, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        HStack(spacing: 9) {
            Text(title)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(Color.lensMuted)
                .frame(width: 52, alignment: .leading)
            Slider(value: value, in: range, step: 1)
                .tint(Color(red: 0.38, green: 0.82, blue: 0.67))
                .padding(.horizontal, 10)
                .frame(height: 28)
                .background {
                    Capsule().fill(Color.black.opacity(0.22))
                }
                .overlay {
                    Capsule().stroke(Color.white.opacity(0.09), lineWidth: 0.8)
                }
            Text(String(format: "%+.0f pt", value.wrappedValue))
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(Color.lensMuted)
                .frame(width: 55, alignment: .trailing)
        }
    }

    private func sectionTitle(_ title: String, subtitle: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(Color.lensInk)
            Text(subtitle)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(Color.lensMuted)
            Spacer()
        }
        .padding(.horizontal, 15)
        .padding(.top, 14)
        .padding(.bottom, 9)
    }

    private func toggleRow(_ title: String, detail: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.lensInk)
                Text(detail)
                    .font(.system(size: 10))
                    .foregroundStyle(Color.lensMuted)
            }
            Spacer()
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .tint(Color(red: 0.28, green: 0.70, blue: 0.55))
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 10)
    }

    private var divider: some View {
        Rectangle()
            .fill(Color.white.opacity(0.085))
            .frame(height: 1)
            .padding(.leading, 15)
    }
}

final class SettingsWindowController: NSWindowController, NSWindowDelegate {
    private let settings: AppSettings
    private let status: AppStatus
    private let onAccessibility: () -> Void
    private let onResetAccessibility: () -> Void

    init(
        settings: AppSettings,
        status: AppStatus,
        onAccessibility: @escaping () -> Void,
        onResetAccessibility: @escaping () -> Void
    ) {
        self.settings = settings
        self.status = status
        self.onAccessibility = onAccessibility
        self.onResetAccessibility = onResetAccessibility
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 650, height: 710),
            styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.titlebarSeparatorStyle = .none
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.appearance = NSAppearance(named: .darkAqua)
        window.isMovableByWindowBackground = true
        window.center()
        super.init(window: window)
        window.delegate = self
        let hosting = NSHostingView(
            rootView: LensSettingsView(
                settings: settings,
                status: status,
                onAccessibility: onAccessibility,
                onResetAccessibility: onResetAccessibility
            )
        )
        window.contentView = LensChrome.makeSettingsBackdrop(hosting: hosting)
    }

    required init?(coder: NSCoder) { nil }

    func present() {
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
