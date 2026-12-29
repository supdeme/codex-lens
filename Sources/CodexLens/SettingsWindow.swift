import AppKit
import Combine
import CodexLensCore
import SwiftUI

final class AppStatus: ObservableObject {
    @Published var accessibilityTrusted = false
    @Published var codexRunning = false
    @Published var today = MoneyTotals()
    @Published var message = ""
    @Published var customIconRevision = 0
    @Published var conversations: [ConversationUsage] = []
    @Published var currentConversationID: String?
}

private extension Color {
    static let lensInk = Color(red: 0.95, green: 0.98, blue: 0.97)
    static let lensMuted = Color(red: 0.66, green: 0.73, blue: 0.71)
    static let lensGreen = Color(red: 0.55, green: 0.94, blue: 0.76)
    static let lensBlue = Color(red: 0.67, green: 0.82, blue: 0.98)
    static let lensTeal = Color(red: 0.24, green: 0.72, blue: 0.64)
}

private struct LensAmbientBackdrop: View {
    let accent: Color

    var body: some View {
        ZStack {
            Color(red: 0.035, green: 0.065, blue: 0.060).opacity(0.30)
            RadialGradient(
                colors: [accent.opacity(0.24), .clear],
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
    let onChooseIcon: () -> Void
    let onResetIcon: () -> Void

    private let placementSegmentWidth: CGFloat = 96
    private let placementSegmentSpacing: CGFloat = 3

    private var palette: ThemePalette { ThemePalette(hex: settings.themeHex) }
    private var themeColor: Color { palette.color }
    private var themeDeep: Color { palette.deepColor }

    var body: some View {
        ZStack {
            LensAmbientBackdrop(accent: themeColor)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    if !status.accessibilityTrusted { permissionBanner }
                    overview
                    appearanceCard
                    unitsCard
                    conversationCard
                    displayCard
                    footer
                }
                .padding(24)
            }
            .scrollIndicators(.hidden)
        }
        .frame(minWidth: 650, idealWidth: 650, minHeight: 680, idealHeight: 680)
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        HStack(spacing: 13) {
            ZStack {
                Image(systemName: "timer")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(themeColor)
            }
            .frame(width: 46, height: 46)
            .lensGlassSurface(cornerRadius: 15, tint: themeColor.opacity(0.14), interactive: true)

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
                    .fill(status.codexRunning ? themeColor : Color.gray)
                    .frame(width: 6, height: 6)
                    .shadow(color: status.codexRunning ? themeColor.opacity(0.55) : .clear, radius: 4)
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
                    Text(LensFormat.cost(status.today.costCNY, unit: settings.costUnit))
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(themeColor)
                    Text(LensFormat.tokens(status.today.tokens, style: settings.tokenUnit) + " tokens")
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
        .lensGlassSurface(cornerRadius: 24, tint: themeColor.opacity(0.055))
    }

    private var displayCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionTitle("聊天界面显示", subtitle: "以置顶玻璃薄层贴在原生控件旁边，不修改 Codex 应用本身")
            toggleRow("启用界面叠加显示", detail: "关闭后不绘制计时、结果条与今日估算", isOn: $settings.overlaysEnabled)
            divider
            toggleRow("显示玻璃胶囊背景", detail: "关闭后计时、结果与今日估算只保留文字，背景完全透明", isOn: $settings.overlayGlassBackgroundEnabled)
                .disabled(!settings.overlaysEnabled)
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

    private var appearanceCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionTitle("外观", subtitle: "主题色与 App 图标只保存在这台 Mac 上")
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("主题色").font(.system(size: 12, weight: .semibold)).foregroundStyle(Color.lensInk)
                    Text("影响数字强调、选中指示片、按钮与玻璃染色")
                        .font(.system(size: 10)).foregroundStyle(Color.lensMuted)
                }
                Spacer(minLength: 6)
                HStack(spacing: 7) {
                    ForEach(Array(ThemePalette.presets.enumerated()), id: \.offset) { _, item in
                        let selected = palette.hex == item.palette.hex
                        Button { settings.themeHex = item.palette.hex } label: {
                            ZStack {
                                Circle().fill(item.palette.color)
                                if selected {
                                    Circle().stroke(Color.white.opacity(0.95), lineWidth: 2)
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 9, weight: .heavy))
                                        .foregroundStyle(Color.black.opacity(0.68))
                                }
                            }
                            .frame(width: 24, height: 24)
                            .shadow(color: item.palette.color.opacity(selected ? 0.55 : 0.18), radius: selected ? 6 : 2)
                        }
                        .buttonStyle(.plain)
                        .help(item.name)
                        .accessibilityLabel("\(item.name)主题色")
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                    ColorPicker("", selection: themeColorBinding, supportsOpacity: false)
                        .labelsHidden()
                        .frame(width: 28)
                        .help("自定义主题色")
                }
            }
            .padding(.horizontal, 15).padding(.vertical, 10)
            divider
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("玻璃透明度").font(.system(size: 12, weight: .semibold)).foregroundStyle(Color.lensInk)
                    Text("越高越接近无色 clear glass，越低染色与高光越浓")
                        .font(.system(size: 10)).foregroundStyle(Color.lensMuted)
                }
                Spacer(minLength: 8)
                Slider(value: transparencyBinding, in: 0...1)
                    .frame(width: 170)
                    .tint(.blue)
                Text("\(Int((settings.glassTransparency * 100).rounded()))%")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(Color.lensMuted)
                    .frame(width: 34, alignment: .trailing)
            }
            .padding(.horizontal, 15).padding(.vertical, 10)
            divider
            HStack(spacing: 12) {
                Image(nsImage: AppIconStore.iconForDisplay())
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 44, height: 44)
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .stroke(Color.white.opacity(0.14), lineWidth: 0.8)
                    }
                VStack(alignment: .leading, spacing: 2) {
                    Text("App 图标").font(.system(size: 12, weight: .semibold)).foregroundStyle(Color.lensInk)
                    Text(AppIconStore.hasCustomIcon ? "正在使用自定义图标，应用于 Dock 与切换器" : "选择本地图片，自动裁成 1024 px 圆角图标")
                        .font(.system(size: 10)).foregroundStyle(Color.lensMuted)
                }
                Spacer(minLength: 8)
                footerButton("选择图片…", color: Color.lensInk, action: onChooseIcon)
                if AppIconStore.hasCustomIcon {
                    footerButton("恢复默认", color: Color.orange.opacity(0.94), action: onResetIcon)
                }
            }
            .padding(.horizontal, 15).padding(.vertical, 11)
        }
        .lensGlassSurface(cornerRadius: 24, tint: themeColor.opacity(0.045))
    }

    private var themeColorBinding: Binding<Color> {
        Binding(
            get: { palette.color },
            set: { settings.themeHex = ThemePalette(color: $0).hex }
        )
    }

    private var transparencyBinding: Binding<Double> {
        Binding(
            get: { settings.glassTransparency },
            set: { proposed in
                let rounded = (proposed * 20).rounded() / 20
                if rounded != settings.glassTransparency { settings.glassTransparency = rounded }
            }
        )
    }

    private var unitsCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionTitle("单位显示", subtitle: "只改变顶部与设置页的写法，不改变原始数值与估算")
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Token 单位").font(.system(size: 12, weight: .semibold)).foregroundStyle(Color.lensInk)
                    Text("K/M 简洁，万/亿适合中文，完整数字保留全部数位")
                        .font(.system(size: 10)).foregroundStyle(Color.lensMuted)
                }
                Spacer()
                Menu {
                    Button("K / M") { settings.tokenUnit = .compact }
                    Button("万 / 亿") { settings.tokenUnit = .chinese }
                    Button("完整数字") { settings.tokenUnit = .full }
                } label: {
                    unitMenuLabel(tokenUnitTitle)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }
            .padding(.horizontal, 15).padding(.vertical, 9)
            divider
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("费用单位").font(.system(size: 12, weight: .semibold)).foregroundStyle(Color.lensInk)
                    Text("仅切换 ¥ 与 CNY 写法，仍按人民币估算")
                        .font(.system(size: 10)).foregroundStyle(Color.lensMuted)
                }
                Spacer()
                Menu {
                    Button("¥") { settings.costUnit = .symbol }
                    Button("CNY") { settings.costUnit = .code }
                } label: {
                    unitMenuLabel(costUnitTitle)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }
            .padding(.horizontal, 15).padding(.vertical, 9)
            divider
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("上一轮用时").font(.system(size: 12, weight: .semibold)).foregroundStyle(Color.lensInk)
                    Text("中文易读，时钟格式更紧凑；不影响运行中的计时方式")
                        .font(.system(size: 10)).foregroundStyle(Color.lensMuted)
                }
                Spacer()
                Menu {
                    Button("1分20秒") { settings.durationStyle = .chinese }
                    Button("01:20") { settings.durationStyle = .clock }
                } label: {
                    unitMenuLabel(durationStyleTitle)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }
            .padding(.horizontal, 15).padding(.vertical, 9)
        }
        .lensGlassSurface(cornerRadius: 24, tint: Color.lensBlue.opacity(0.035))
    }

    private var tokenUnitTitle: String {
        switch settings.tokenUnit {
        case .compact: return "K / M"
        case .chinese: return "万 / 亿"
        case .full: return "完整数字"
        }
    }

    private var costUnitTitle: String {
        settings.costUnit == .code ? "CNY" : "¥"
    }

    private var durationStyleTitle: String {
        settings.durationStyle == .clock ? "01:20" : "1分20秒"
    }

    private func unitMenuLabel(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(Color.lensInk)
            .frame(minWidth: 86, alignment: .trailing)
            .frame(height: 30)
            .contentShape(Rectangle())
    }

    private var conversationCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionTitle(
                "对话累计",
                subtitle: status.conversations.isEmpty ? "还没有可显示的用量记录" : "共 \(status.conversations.count) 个对话 · 按最近使用排序"
            )
            if status.conversations.isEmpty {
                Text("完成任意一轮对话后，这里会显示该对话历史累计的费用与 token。")
                    .font(.system(size: 10.5))
                    .foregroundStyle(Color.lensMuted)
                    .padding(.horizontal, 15)
                    .padding(.bottom, 14)
            } else {
                ForEach(Array(status.conversations.enumerated()), id: \.element.id) { index, item in
                    let isCurrent = status.currentConversationID == item.id
                    HStack(spacing: 10) {
                        Circle()
                            .fill(isCurrent ? themeColor : Color.white.opacity(0.18))
                            .frame(width: 7, height: 7)
                            .shadow(color: isCurrent ? themeColor.opacity(0.55) : .clear, radius: 4)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.title)
                                .font(.system(size: 11.5, weight: isCurrent ? .semibold : .medium))
                                .foregroundStyle(Color.lensInk.opacity(isCurrent ? 1 : 0.86))
                                .lineLimit(1)
                                .truncationMode(.tail)
                            if isCurrent {
                                Text("当前对话")
                                    .font(.system(size: 9, weight: .semibold))
                                    .foregroundStyle(themeColor)
                            }
                        }
                        Spacer(minLength: 12)
                        VStack(alignment: .trailing, spacing: 1) {
                            Text(LensFormat.cost(item.costCNY, unit: settings.costUnit))
                                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(themeColor)
                            Text(LensFormat.tokens(item.tokens, style: settings.tokenUnit) + " tokens")
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                .foregroundStyle(Color.lensBlue.opacity(0.92))
                        }
                        .fixedSize(horizontal: true, vertical: false)
                    }
                    .padding(.horizontal, 15)
                    .padding(.vertical, 9)
                    .background(isCurrent ? themeColor.opacity(0.045) : Color.clear)
                    if index < status.conversations.count - 1 { divider }
                }
            }
        }
        .lensGlassSurface(cornerRadius: 24, tint: themeColor.opacity(0.03))
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Text(footerStatus)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(Color.lensMuted)
            Spacer()
            if !status.accessibilityTrusted {
                footerButton("重置旧授权", color: Color.orange.opacity(0.94), action: onResetAccessibility)
            }
            footerButton("重新检测权限", color: Color.lensInk, action: onAccessibility)
        }
        .padding(.horizontal, 2)
        .padding(.top, 2)
    }

    private func footerButton(_ title: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(color)
                .padding(.horizontal, 14)
                .frame(height: 30)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .lensGlassSurface(cornerRadius: 15, tint: themeColor.opacity(0.10), interactive: true)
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
                .foregroundStyle(selected ? (palette.isNeutral ? Color.black.opacity(0.76) : Color.white) : Color.lensMuted)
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
                        themeColor.opacity(0.94),
                        themeDeep.opacity(0.92),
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
            .shadow(color: themeDeep.opacity(0.50), radius: 8, y: 3)
    }

    private func offsetRow(title: String, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        let wholePointValue = Binding<Double>(
            get: { value.wrappedValue },
            set: { proposed in
                let rounded = proposed.rounded()
                if rounded != value.wrappedValue { value.wrappedValue = rounded }
            }
        )
        return HStack(spacing: 9) {
            Text(title)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(Color.lensMuted)
                .frame(width: 52, alignment: .leading)
            Slider(value: wholePointValue, in: range)
                .controlSize(.regular)
                .frame(height: 24)
                .tint(.blue)
            OffsetNumberInput(value: value, range: range)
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
                .tint(.blue)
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

private struct OffsetNumberInput: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    @State private var draft: String
    @FocusState private var focused: Bool

    init(value: Binding<Double>, range: ClosedRange<Double>) {
        self._value = value
        self.range = range
        self._draft = State(initialValue: Self.display(value.wrappedValue))
    }

    var body: some View {
        HStack(spacing: 3) {
            TextField("", text: $draft)
                .textFieldStyle(.plain)
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(Color.lensInk)
                .multilineTextAlignment(.trailing)
                .frame(width: 38)
                .focused($focused)
                .onSubmit { commit() }
                .onChange(of: focused) { isFocused in
                    if isFocused {
                        draft = String(Int(value.rounded()))
                        DispatchQueue.main.async {
                            NSApp.sendAction(#selector(NSText.selectAll(_:)), to: nil, from: nil)
                        }
                    } else {
                        commit()
                    }
                }
                .onChange(of: value) { newValue in
                    if !focused { draft = Self.display(newValue) }
                }
                .accessibilityLabel("数值偏移")
            Text("pt")
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(Color.lensMuted)
        }
        .padding(.horizontal, 8)
        .frame(width: 72, height: 26)
        .background { Capsule().fill(Color.black.opacity(0.22)) }
        .overlay { Capsule().stroke(focused ? Color.white.opacity(0.30) : Color.white.opacity(0.10), lineWidth: 0.8) }
        .contentShape(Capsule())
        .onTapGesture { focused = true }
    }

    private func commit() {
        let committed = OffsetInputParser.commit(draft, current: value, range: range)
        value = committed
        draft = Self.display(committed)
    }

    private static func display(_ value: Double) -> String {
        String(format: "%+.0f", value.rounded())
    }
}

final class SettingsWindowController: NSWindowController, NSWindowDelegate {
    private let settings: AppSettings
    private let status: AppStatus
    private let onAccessibility: () -> Void
    private let onResetAccessibility: () -> Void
    private let onChooseIcon: () -> Void
    private let onResetIcon: () -> Void
    private var backdropView: NSView?
    private var cancellables = Set<AnyCancellable>()

    init(
        settings: AppSettings,
        status: AppStatus,
        onAccessibility: @escaping () -> Void,
        onResetAccessibility: @escaping () -> Void,
        onChooseIcon: @escaping () -> Void,
        onResetIcon: @escaping () -> Void
    ) {
        self.settings = settings
        self.status = status
        self.onAccessibility = onAccessibility
        self.onResetAccessibility = onResetAccessibility
        self.onChooseIcon = onChooseIcon
        self.onResetIcon = onResetIcon
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 650, height: 680),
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
                onResetAccessibility: onResetAccessibility,
                onChooseIcon: onChooseIcon,
                onResetIcon: onResetIcon
            )
        )
        let backdrop = LensChrome.makeSettingsBackdrop(hosting: hosting)
        window.contentView = backdrop
        backdropView = backdrop
        LensChrome.updateSettingsGlass(backdrop, transparency: settings.glassTransparency)
        settings.$glassTransparency
            .removeDuplicates()
            .sink { [weak self] transparency in
                guard let self, let backdrop = self.backdropView else { return }
                LensChrome.updateSettingsGlass(backdrop, transparency: transparency)
            }
            .store(in: &cancellables)
    }

    required init?(coder: NSCoder) { nil }

    func present() {
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
