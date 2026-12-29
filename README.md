# Codex Lens

> 给 Codex Mac 客户端用的轻量伴随应用：把本轮实时用时、每条回答的估算费用与 token，贴在原生界面旁边；回答结束后还可以响铃、弹窗，或把提醒推送到 iPhone 与 Apple Watch。

**状态：`v0.1.2` Mac 预览版。** 仓库同时包含一个官方格式的 Codex 插件入口（`plugin/codex-lens`）和真正负责界面叠加的 Mac 原生伴随程序。它是非官方、开源、本地优先的实验项目，没有修改 Codex 应用包或其签名。

![实时用时与费用标注概念图](docs/assets/timer-running.png)

## 现在已经能做什么

- **实时用时**：按下回车后，在 Codex 原生“正在思考 / 正在执行”等状态右侧显示 `已用时 00:27`。切换状态不会把总计时清零。
- **每条回答的费用与 token**：完成后的回答，在原生“复制 / 更多 / 时间”后面接上 `¥0.08 · 12.4K tokens`。
- **今日估算条**：在 Codex 标题栏空白处显示本机今天的估算花费和 token。
- **回答完成音**：七种内置声音（清脆、柔和、短促、水滴、弹跳、号角、低沉），可试听、调音量，也可选择自己的音频文件。
- **可选完成弹窗**：在 Codex 窗口右下角显示对话标题、用时、费用和 token；可选 2／4／6／8 秒，或“直到我操作”，点击卡片或重新操作电脑后消失。
- **macOS 系统通知**：Codex 在后台、锁屏或用户正在看其他应用时进入系统通知中心。
- **手机与 Apple Watch 推送**：支持 Bark（iPhone → Apple Watch 通知镜像与触觉提醒）和 ntfy（iPhone / Android）。
- **分别控制**：总提醒、声音、弹窗、手机推送、实时计时、完成费用、今日估算条都有独立开关。

![完成提醒与通知设置概念图](docs/assets/notify-settings.png)

## Mac 预览版怎么运行

### 直接下载

从本仓库的 Releases 下载 `Codex-Lens-0.1.2-macOS-universal.zip`，解压后把 `Codex Lens.app` 放进“应用程序”。

这是 **ad-hoc 签名、尚未经过 Apple 公证的预览包**。如果 macOS 第一次阻止打开，可在 Finder 中对应用点右键 →“打开”；或者在确认来源是本仓库后，仅对这个应用移除下载隔离标记：

```bash
xattr -dr com.apple.quarantine "/Applications/Codex Lens.app"
```

首次启动会打开设置页。

1. 允许应用使用 **辅助功能**：系统设置 → 隐私与安全性 → 辅助功能 → 打开 Codex Lens。
2. 保持 Codex Mac 客户端运行。切回 Codex 后，标题栏右侧应出现今日估算，正在运行的轮次旁应出现实时用时。
3. 如果设置页显示“还需要辅助功能权限”，授权后点“重新检测权限”。

辅助功能权限只用于读取 Codex 窗口中控件的位置与原生状态文字，不用于替你点击或输入。

### 权限显示已打开，应用仍说未授权

预览版使用 ad-hoc 签名。`0.1.0` 的签名指纹会随每次重新编译改变，导致系统设置里留下“开关仍是开的、实际上却属于旧二进制”的记录。`0.1.1` 起改用稳定的预览用途指定要求，并把安装位置固定到 `/Applications/Codex Lens.app`。

从旧预览版升级时，在 Codex Lens 的权限提示里点一次 **重置旧授权**，然后：

1. 完全退出并重新打开 `/Applications/Codex Lens.app`；
2. 系统设置 → 隐私与安全性 → 辅助功能 → 打开 Codex Lens；
3. 再完全退出并重新打开 Codex Lens，让它按新授权启动。

系统通知是另一项权限。点设置页里的 **打开通知设置**，在 系统设置 → 通知 → Codex Lens 中允许通知；也可以在应用内打开“macOS 系统通知”后点刷新。

### 自己构建

需要 macOS 13 或更新版本，以及 Xcode / Swift 命令行工具。

```bash
chmod +x scripts/build-app.sh
./scripts/build-app.sh
open "dist/Codex Lens.app"
```

脚本会编译 `arm64 + x86_64` 通用二进制，生成 `dist/Codex Lens.app` 和可下载的 zip。

## 把完成提醒推到 iPhone 和 Apple Watch

推荐使用 [Bark](https://github.com/Finb/Bark)：它是开源的 iPhone 推送工具，不需要自己维护服务器。

1. 在 iPhone 安装 Bark，允许通知，并在 Apple Watch 上允许镜像 iPhone 通知。
2. 在 Bark 中复制形如 `https://api.day.app/你的设备Key` 的地址。
3. 打开 Codex Lens 设置 →“手机与 Apple Watch 提醒”→ 启用推送 → 选择 Bark → 粘贴地址。
4. 点“发送测试到手表”。手机锁屏时也应收到，手表按系统设置震动。

Bark 地址会存进 macOS 钥匙串。Codex Lens 只在这一个开关打开且一轮真正完成时联网。

静音模式下，Apple Watch 通常仍会为通知提供触觉反馈，但以下系统状态可能阻止提醒：

- 手表没有戴在手腕上，或已开启会屏蔽该 App 的专注模式；
- iPhone / Watch 没有允许 Bark 通知，或关闭了通知镜像；
- Mac 休眠、断网，或 Bark / ntfy 服务不可达。

也可以选 **ntfy**：在手机安装 ntfy App，订阅一个别人猜不到的 Topic，把完整 Topic 地址填入设置。若启用了访问令牌，令牌同样只保存在钥匙串。

完整的逐步操作、Apple Watch 设置、测试结果解释和故障排查见：[手机与 Apple Watch 推送教程](docs/手机与AppleWatch推送教程.md)。

### 推送会包含什么

只有：

- 固定标题“Codex 回答已完成”；
- 对话标题（最多 42 个字符）；
- 本轮用时、估算费用、token 数。

不会发送聊天正文、工具输出、文件内容或本机会话日志。Bark / ntfy 服务及其推送通道仍会看到上述通知字段。

## 费用与 token 是怎么算的

Codex Lens 只读 `~/.codex/sessions/YYYY/MM/DD/rollout-*.jsonl` 中本机已经写入的用量记录：

- token 使用每轮 `usage` 的实际输入、缓存命中输入、输出和总数；推理 token 已包含在输出内，不重复计算。
- 当前内置 DeepSeek V4 系列人民币价格：Flash 每百万 token 的缓存命中 / 未命中输入 / 输出在空闲时段为 `¥0.02 / ¥1 / ¥4`，工作日北京时间 `09:00–12:00` 与 `14:00–18:00` 为 `¥0.04 / ¥2 / ¥8`；Pro 使用对应高档表。
- `cached_input_tokens` 视为 `input_tokens` 的子集，不会把缓存命中部分再按未命中输入重复收费。

这些是 **按公开单价计算的估算值**，不是供应商账单。套餐折扣、赠送额度、调价、失败请求、服务端搜索费用等可能让估算与最终扣款不同。今日估算也只覆盖这台 Mac 上 `~/.codex` 中能找到的会话。

## 隐私与权限

| 权限或数据 | 用途 |
| --- | --- |
| 辅助功能 | 定位 Codex 原生状态行、回答底栏和窗口位置，放置透明、鼠标穿透的叠加层 |
| `~/.codex/sessions` 只读 | 计算用时、token、费用和完成事件；不写入 Codex 日志 |
| 本机提示音 | 播放所选系统声音或你选择的音频文件 |
| 手机推送（可选、默认关闭） | 仅在你填写 Bark / ntfy 地址并开启后发送完成摘要 |

项目不包含遥测、分析 SDK、账号系统或云端数据库。

## 当前限制

- **不是官方 UI 插件**：Codex 桌面端目前没有公开的消息底栏扩展槽，本应用通过 macOS 辅助功能把薄层贴在原生控件旁边。Codex 大改界面后，定位规则可能需要更新。
- **深色外观优先**：浅色主题、窗口缩放、多显示器与非默认字体的显示还没有充分验证。
- **账户余额未接入**：预览版显示的是本机“今日估算”；真实 DeepSeek 余额查询需要你另行提供只读 API Key，放在后续版本。
- **推送未用你的设备代为配置**：Bark / ntfy 请求格式有自动测试，但真正送达需要你把自己的地址填进设置并点测试。
- **预览包未公证**：适合尝鲜与开发，不建议直接分发给不希望处理系统安全提示的用户。
- **Windows 版尚未开始**：界面定位、音频与窗口提醒都是独立平台层；费用和日志解析核心可复用。

## 架构

```text
~/.codex/sessions/*.jsonl
          │ 只读、增量解析
          ▼
SessionMonitor ──► TurnRecord（token、费用、开始/结束、线程）
          │                         │
          │ task_complete            ▼
          ├──────────────► SoundPlayer / NotificationPresenter / RemoteNotifier
          │
          ▼
AXBridge ──► Codex 原生控件的屏幕位置
          │
          ▼
OverlayController ──► 鼠标穿透的计时、费用、token、今日估算薄层
```

主要文件：

- `Sources/CodexLens/SessionMonitor.swift`：会话日志增量解析与完成事件。
- `Sources/CodexLens/Pricing.swift`：峰谷时段与估算费用。
- `Sources/CodexLens/AXBridge.swift`：只读辅助功能定位。
- `Sources/CodexLens/OverlayController.swift`：原生透明叠加层。
- `Sources/CodexLens/NotificationPresenter.swift`：应用内完成弹窗与队列。
- `Sources/CodexLens/RemoteNotifier.swift`：Bark / ntfy 推送。
- `Sources/CodexLens/SettingsWindow.swift`：Mac 设置窗口。
- `plugin/codex-lens/`：官方格式 Codex 插件，包含查询与配置技能、清单和图标。

## 开发与验证

```bash
swift test
./scripts/build-app.sh
.build/out/Products/Release/CodexLens --diagnose
```

`--diagnose` 只输出窗口/状态位置、匹配到的线程、可见底栏时间及今日汇总，不输出聊天正文。测试覆盖峰谷时段、缓存 token 计价、格式化、日志增量读取、完成事件去重、Bark 请求与 ntfy 请求。

## 路线图

- 用真实 Mac 界面继续校准实时计时、滚动后的完成费用、深浅主题与多窗口。
- 可选接入 DeepSeek 账户余额与官方用量接口。
- 更丰富的弹窗样式、按工作日/窗口是否在前台决定提醒方式。
- 打包签名、公证、自动更新；准备清楚的 Hub 上架说明与权限披露。
- Windows 适配。

欢迎通过 GitHub Issues 报告 Codex 版本、macOS 版本、窗口缩放比例与复现步骤；请勿附带含私人对话的日志。

## License

MIT。见 [LICENSE](LICENSE)。
