import AppKit
import SwiftUI

final class AppStatus: ObservableObject {
    @Published var accessibilityTrusted = false
    @Published var codexRunning = false
    @Published var today = MoneyTotals()
    @Published var message = ""
    @Published var notificationStatus = "检查中"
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
    let onPreview: () -> Void
    let onChooseSound: () -> Void
    let onAccessibility: () -> Void
    let onTestRemote: () -> Void
    let onResetAccessibility: () -> Void
    let onNotificationSettings: () -> Void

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
                Text("专注实时用时、每条回复费用与 token").font(.system(size: 11.5)).foregroundStyle(Color.lensMuted)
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
                Text("授权后，计时与费用才能贴在 Codex 原生的状态行和回答底栏上。").font(.system(size: 10.5)).foregroundStyle(Color.lensMuted)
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
                Text("DeepSeek-Flash 峰谷价估算").font(.system(size: 10.5)).foregroundStyle(Color.lensMuted)
                Text("只读本机会话日志，不上传对话内容").font(.system(size: 10)).foregroundStyle(Color.lensMuted.opacity(0.75))
            }
        }
        .padding(14)
        .background(cardBackground)
    }

    private var reminderCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionTitle("回答完成提醒", subtitle: "只在助手完成本轮并重新等待输入时触发")
            toggleRow("启用回答完成提醒", detail: "总开关；关闭后提示音与弹窗都不触发", isOn: $settings.reminderEnabled)
            divider
            toggleRow("提示音", detail: "完成本轮时播放，可独立关闭", isOn: $settings.soundEnabled).disabled(!settings.reminderEnabled)
            if settings.soundEnabled && settings.reminderEnabled {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("内置铃声").font(.system(size: 10.5, weight: .medium)).foregroundStyle(Color.lensMuted)
                        Spacer()
                        Button(action: onPreview) { Label("试听当前声音", systemImage: "speaker.wave.2.fill") }
                            .buttonStyle(.plain).font(.system(size: 10.5, weight: .medium)).foregroundStyle(Color.lensGreen)
                            .padding(.horizontal, 9).frame(height: 27)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color.lensGreen.opacity(0.10)))
                    }
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 7), count: 4), spacing: 7) {
                        ForEach(AppSettings.presets) { preset in
                            Button {
                                settings.soundID = preset.id
                                onPreview()
                            } label: {
                                Text(preset.title).font(.system(size: 10.5, weight: .medium))
                                    .frame(maxWidth: .infinity).frame(height: 27)
                                    .background(RoundedRectangle(cornerRadius: 8).fill(settings.soundID == preset.id ? Color.lensGreen.opacity(0.13) : Color.white.opacity(0.025)))
                                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(settings.soundID == preset.id ? Color.lensGreen.opacity(0.22) : Color.white.opacity(0.06), lineWidth: 1))
                                    .foregroundStyle(settings.soundID == preset.id ? Color.lensGreen : Color.lensMuted)
                            }.buttonStyle(.plain)
                        }
                        Button {
                            onChooseSound()
                            if settings.soundID == "custom" { onPreview() }
                        } label: {
                            Label(settings.soundID == "custom" ? settings.currentSoundTitle : "自定义音频…", systemImage: "square.and.arrow.up")
                                .font(.system(size: 10.5, weight: .medium)).frame(maxWidth: .infinity).frame(height: 27)
                                .background(RoundedRectangle(cornerRadius: 8).fill(settings.soundID == "custom" ? Color.lensGreen.opacity(0.13) : Color.white.opacity(0.025)))
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(settings.soundID == "custom" ? Color.lensGreen.opacity(0.22) : Color.white.opacity(0.07), lineWidth: 1))
                                .foregroundStyle(settings.soundID == "custom" ? Color.lensGreen : Color.lensMuted)
                        }.buttonStyle(.plain).lineLimit(1)
                    }
                    HStack(spacing: 9) {
                        Image(systemName: "speaker").font(.system(size: 11)).foregroundStyle(Color.lensMuted)
                        Slider(value: $settings.volume, in: 0...1).tint(Color(red: 0.40, green: 0.73, blue: 0.59))
                        Text("\(Int((settings.volume * 100).rounded()))%").font(.system(size: 10.5, design: .monospaced)).foregroundStyle(Color.lensMuted).frame(width: 34, alignment: .trailing)
                        Image(systemName: "speaker.wave.3.fill").font(.system(size: 11)).foregroundStyle(Color.lensMuted)
                    }
                }
                .padding(.leading, 43).padding(.trailing, 14).padding(.bottom, 13).disabled(!settings.reminderEnabled)
            }
            divider
            toggleRow("应用内完成弹窗", detail: "在 Codex 窗口右下角显示；点击即可提前收起", isOn: $settings.popupEnabled).disabled(!settings.reminderEnabled)
            if settings.popupEnabled && settings.reminderEnabled {
                HStack {
                    Text("停留时间").font(.system(size: 11)).foregroundStyle(Color.lensMuted)
                    Spacer()
                    Picker("", selection: $settings.popupDuration) {
                        Text("2 秒").tag(2.0); Text("4 秒").tag(4.0); Text("6 秒").tag(6.0); Text("8 秒").tag(8.0); Text("直到我操作").tag(0.0)
                    }.labelsHidden().pickerStyle(.segmented).frame(width: 330)
                }.padding(.leading, 43).padding(.trailing, 14).padding(.bottom, 13).disabled(!settings.reminderEnabled)
            }
            divider
            toggleRow("macOS 系统通知", detail: "进入通知中心；Codex 在后台、锁屏或你看别的应用时仍能看到", isOn: $settings.systemNotificationsEnabled).disabled(!settings.reminderEnabled)
            if settings.systemNotificationsEnabled && settings.reminderEnabled {
                HStack(spacing: 7) {
                    Circle().fill(status.notificationStatus == "已允许" ? Color.lensGreen : Color.orange).frame(width: 6, height: 6)
                    Text("系统通知权限：\(status.notificationStatus)").font(.system(size: 10)).foregroundStyle(Color.lensMuted)
                    Spacer()
                    Button("打开通知设置", action: onNotificationSettings).buttonStyle(.plain).font(.system(size: 10.5, weight: .medium)).foregroundStyle(Color.lensGreen)
                }.padding(.leading, 43).padding(.trailing, 14).padding(.bottom, 11)
            }
        }
        .background(cardBackground)
        .opacity(settings.reminderEnabled ? 1 : 0.76)
    }

    private var displayCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionTitle("聊天界面显示", subtitle: "以置顶薄层贴在原生控件旁边，不修改 Codex 应用本身")
            toggleRow("启用界面叠加显示", detail: "关闭后仍可保留完成提示音和弹窗", isOn: $settings.overlaysEnabled)
            divider
            toggleRow("实时用时", detail: "在“正在思考”或运行状态右侧显示本轮已经过了多久", isOn: $settings.liveTimerEnabled).disabled(!settings.overlaysEnabled)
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

    private var phoneCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionTitle("手机与 Apple Watch 提醒", subtitle: "人离开屏幕或电脑静音时，把完成提醒推到手腕上")
            toggleRow("推送到手机", detail: "通过 Bark 或 ntfy 发送；与电脑提示音、弹窗可以同时开启", isOn: $settings.remoteEnabled).disabled(!settings.reminderEnabled)
            if settings.remoteEnabled && settings.reminderEnabled {
                VStack(alignment: .leading, spacing: 10) {
                    Picker("", selection: $settings.remoteProvider) {
                        Text("Bark · iPhone / Apple Watch").tag("bark")
                        Text("ntfy · iPhone / Android").tag("ntfy")
                    }.labelsHidden().pickerStyle(.segmented)

                    if settings.remoteProvider == "bark" {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("Bark 推送地址或设备 Key").font(.system(size: 10.5, weight: .medium)).foregroundStyle(Color.lensMuted)
                            SecureField("https://api.day.app/你的设备Key", text: $settings.barkURL)
                                .textFieldStyle(.roundedBorder).font(.system(size: 11, design: .monospaced))
                            Text("在 iPhone 的 Bark 里复制推送地址。完成时经系统通知镜像到 Apple Watch；静音模式下仍可震动，需允许 Bark 通知且不要被专注模式拦截。")
                                .font(.system(size: 9.5)).foregroundStyle(Color.lensMuted.opacity(0.86)).fixedSize(horizontal: false, vertical: true)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 7) {
                            Text("ntfy Topic 地址").font(.system(size: 10.5, weight: .medium)).foregroundStyle(Color.lensMuted)
                            TextField("https://ntfy.sh/your-private-topic", text: $settings.ntfyURL)
                                .textFieldStyle(.roundedBorder).font(.system(size: 11, design: .monospaced))
                            Text("访问令牌（可选）").font(.system(size: 10.5, weight: .medium)).foregroundStyle(Color.lensMuted)
                            SecureField("tk_…", text: $settings.ntfyToken).textFieldStyle(.roundedBorder).font(.system(size: 11, design: .monospaced))
                            Text("iPhone 或 Android 安装 ntfy 并订阅同一个 Topic；iPhone 通知同样可镜像到 Apple Watch。")
                                .font(.system(size: 9.5)).foregroundStyle(Color.lensMuted.opacity(0.86)).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    HStack {
                        Text("推送标题、对话名、用时、费用与 token；不发送聊天正文。")
                            .font(.system(size: 9.5)).foregroundStyle(Color.lensMuted.opacity(0.8))
                        Spacer()
                        Button("发送测试到手表", action: onTestRemote)
                            .buttonStyle(.plain).font(.system(size: 10.5, weight: .medium)).foregroundStyle(Color.lensGreen)
                            .padding(.horizontal, 10).frame(height: 28)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color.lensGreen.opacity(0.11)))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.lensGreen.opacity(0.16), lineWidth: 1))
                            .disabled(!remoteConfigurationReady)
                            .opacity(remoteConfigurationReady ? 1 : 0.48)
                    }
                }
                .padding(.leading, 14).padding(.trailing, 14).padding(.bottom, 13).disabled(!settings.reminderEnabled)
            }
        }
        .background(cardBackground)
        .opacity(settings.reminderEnabled ? 1 : 0.76)
    }

    private var focusNotice: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "scope").font(.system(size: 15, weight: .medium)).foregroundStyle(Color.lensGreen)
            VStack(alignment: .leading, spacing: 3) {
                Text("当前专注版只处理时间与费用").font(.system(size: 12, weight: .semibold)).foregroundStyle(Color.lensInk)
                Text("完成提示音、应用内弹窗、系统通知和手机／Apple Watch 推送已从本版本界面移出并暂停触发，后续由独立通知工具提供。").font(.system(size: 10.5)).foregroundStyle(Color.lensMuted).fixedSize(horizontal: false, vertical: true)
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

    private var remoteConfigurationReady: Bool {
        if settings.remoteProvider == "bark" { return !settings.barkURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        return !settings.ntfyURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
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
    private let onPreview: () -> Void
    private let onChoose: () -> Void
    private let onAccessibility: () -> Void
    private let onTestRemote: () -> Void
    private let onResetAccessibility: () -> Void
    private let onNotificationSettings: () -> Void

    init(settings: AppSettings, status: AppStatus, onPreview: @escaping () -> Void, onChoose: @escaping () -> Void, onAccessibility: @escaping () -> Void, onTestRemote: @escaping () -> Void, onResetAccessibility: @escaping () -> Void, onNotificationSettings: @escaping () -> Void) {
        self.settings = settings
        self.status = status
        self.onPreview = onPreview
        self.onChoose = onChoose
        self.onAccessibility = onAccessibility
        self.onTestRemote = onTestRemote
        self.onResetAccessibility = onResetAccessibility
        self.onNotificationSettings = onNotificationSettings
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 650, height: 710), styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView], backing: .buffered, defer: false)
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.backgroundColor = NSColor(red: 0.118, green: 0.129, blue: 0.122, alpha: 1)
        window.isMovableByWindowBackground = true
        window.center()
        super.init(window: window)
        window.delegate = self
        window.contentView = NSHostingView(rootView: LensSettingsView(settings: settings, status: status, onPreview: onPreview, onChooseSound: onChoose, onAccessibility: onAccessibility, onTestRemote: onTestRemote, onResetAccessibility: onResetAccessibility, onNotificationSettings: onNotificationSettings))
    }

    required init?(coder: NSCoder) { nil }

    func present() {
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
