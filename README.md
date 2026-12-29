# Codex Lens

> 给 Codex Mac 客户端用的轻量原生伴随应用：实时显示本轮用时，每轮结束后稳定保留估算费用和 token，不修改 Codex 应用包。

**状态：v0.8.0 Mac 专注预览版。** 主应用只负责实时用时、每轮费用、今日估算和显示位置。默认固定跟随 Codex 窗口；下一轮开始时从上一轮结果切回计时。界面拥抱 macOS 原生 Liquid Glass：新系统使用系统玻璃材质，旧系统回退到系统模糊材质。声音、弹窗、系统通知和手机推送全部留在同仓库独立的 `notify-macos/`，主应用不会加载或启动它们。

<img src="docs/assets/app-icon.png" width="104" align="right" alt="Codex Lens 计时图标">

<img src="docs/assets/ui-glass-settings.jpg" width="650" alt="Codex Lens v0.8.0 Liquid Glass 设置页">

## 现在已经能做什么

- **实时用时**：默认固定在 Codex 标题栏的窗口坐标中，从日志的 `started_at` 计算本轮已经等待多久。“正在思考／正在执行／命令已运行”等状态切换不会改变计时位置，也不会清零。
- **每轮结果条**：本轮完成后显示 `上一轮 ¥0.1234 · 8.87M tokens · 用时 1分20秒`，一直保留到下一轮开始；原生回答底栏恰好可定位时，仍可附加回答后的费用标签。
- **按对话隔离**：轻量读取 Codex 标题栏中的当前会话名，并精确映射到对应日志线程。切换到另一个已打开对话时，上一轮费用、token 与用时立即换成该对话自己的最后结果；暂时没有结果就不显示，绝不借用另一个对话的数据。
- **今日估算**：在标题栏右侧汇总这台 Mac 今天读到的估算花费和总 token，这一项继续跨所有对话汇总，不随当前对话改变。
- **顶部外观可选**：新增“显示玻璃胶囊背景”开关。开启时用透明折射玻璃、顶部高光与渐变压边承载文字；关闭后去掉全部底板，只保留带轻微阴影的计时、费用与 token 文字。
- **单位显示可选**：设置页“单位显示”卡片允许分别选择 Token 的 `K/M`、`万/亿`、完整数字，费用前缀 `¥` 或 `CNY`，以及上一轮用时的中文或 `mm:ss` 时钟格式；今日估算、上一轮结果与底栏标签同步采用。
- **Liquid Glass 界面**：设置页使用整窗原生玻璃、分层玻璃卡片和交互式胶囊按钮；位置选择器由固定 96 pt 轨道的同一块玻璃指示片以显式偏移弹簧滑动。系统开关与连续滑杆使用 macOS 原生蓝色 Liquid Glass 外观，不再叠加绿色染色或密集刻度；滑杆仍按 1 pt 量化并保持整数偏移。
- **图标选定 B 方案**：采用“原版去底栏”候选——保留最初深绿色、薄荷绿进度环与时钟指针，移除底部状态条并让表盘居中。源码为 `Resources/AppIcon.svg`，`scripts/build-icon.sh` 可重建 `.icns`。
- **主题色与透明度**：外观卡片提供薄荷、海蓝、紫罗兰、珊瑚、柠檬、樱粉、无色七个预设，也可用系统取色器任选颜色；玻璃透明度 0–100% 可调，默认 35%，会实时更新设置窗口染色和顶部 clear glass 的高光强度。
- **自定义 App 图标**：可选择本地图片，自动居中裁成 1024 px 圆角透明 PNG，保存到本机 Application Support 并立即用于 Dock／切换器；应用包与 Finder 中的内置图标不会被改写，可随时恢复默认。
- **位置可调**：默认“固定位置”，也可选“状态右侧”或“状态下方”，并做水平和垂直微调。拖动 Codex 窗口时，伴随层按屏幕刷新节奏跟随。
- **可直接输入偏移量**：左右／上下微调右侧的 `+0 pt` 是可编辑数字输入框，支持正负整数和小数；回车或失焦时四舍五入、限制到滑杆范围并同步滑杆。
- **长信息保持单行**：实时计时／上一轮结果与今日估算始终位于同一行。默认位置能容纳时保持原位；内容过宽时自动向左移动，紧贴今日估算左侧并保留 12 pt 间距，不会换成两行，也不会在关闭玻璃背景时叠字。
- **对话累计**：设置页按最近使用排序列出所有产生用量的对话，每行显示该对话历史累计费用与总 token，并高亮当前对话；累计数字同样遵循费用与 Token 单位选项。
- **安静且本地优先**：只读本机会话日志，不写入 Codex 日志；主应用不响铃、不弹窗、不请求通知权限、不读取推送凭据。

## 为什么仍然需要轻量伴随程序

Codex 官方插件可以打包技能、MCP 工具、钩子和资源，但当前 Codex Mac 客户端没有向普通插件开放“在原生窗口上方持续绘制任意 UI”的公共扩展槽。插件里的 MCP App 可选 UI 也由支持它的宿主决定是否渲染，不能据此承诺在 Codex 窗口内常驻叠加。

因此仓库里的 [plugin/codex-lens](plugin/codex-lens/) 负责查询本机估算、安装引导和诊断；真正持续显示在任意 Codex 窗口状态的用时与费用，仍由一个约 1 MB 量级的原生菜单栏程序完成。它不依赖 Electron、浏览器运行时或常驻后台守护进程，也不需要修改、注入或重新签名 Codex。

## Mac 预览版

从 Releases 下载 `Codex-Lens-0.8.0-macOS-universal.zip`，解压后将 `Codex Lens.app` 放入“应用程序”。同时提供同名 SHA-256 文件；也可以在终端运行：

```bash
shasum -a 256 "Codex-Lens-0.8.0-macOS-universal.zip"
```

这是 **ad-hoc 签名、尚未经过 Apple 公证的预览包**。如果 macOS 第一次阻止打开，在 Finder 中对应用右键 →“打开”。只对确认来自本仓库的构建使用以下处理：

```bash
xattr -dr com.apple.quarantine "/Applications/Codex Lens.app"
```

首次启动可授予 **辅助功能** 权限。它用于读取 Codex 窗口和可选原生控件的位置；固定模式的核心计时来自只读日志与窗口边界。设置页能直接打开对应系统设置并重新检测权限；预览构建使用稳定的包标识，避免普通重编导致授权失效。

## 构建与验证

需要 macOS 13 或更新版本，以及 Xcode／Swift 命令行工具。

```bash
swift test
swift test --package-path notify-macos
./scripts/build-app.sh
open "dist/Codex Lens.app"
```

修改图标源文件后可单独运行 `./scripts/build-icon.sh`，脚本会从 SVG 渲染 16–1024 px 的 iconset 并生成 `Resources/AppIcon.icns`。

构建脚本生成 `arm64 + x86_64` 通用二进制、`dist/Codex Lens.app`、版本化 zip 与 SHA-256 文件。安装程序不包含通知模块。

也可以只做不输出聊天正文的本地诊断：

```bash
"/Applications/Codex Lens.app/Contents/MacOS/CodexLens" --diagnose
```

诊断只打印窗口坐标、原生状态坐标、匹配到的会话标识、底部时间锚点与今日汇总。

## 费用与 token 怎么算

Codex Lens 只读 `~/.codex/sessions/YYYY/MM/DD/rollout-*.jsonl` 已写入的用量记录：

- token 使用每轮的 `usage`；`cached_input_tokens` 视为 `input_tokens` 的子集，推理 token 已在输出中，不重复累计。
- 支持 DeepSeek Flash／Pro 两档峰谷估算。工作日北京时间 `09:00–12:00`、`14:00–18:00` 为高峰，其余为空闲；边界按半开区间处理。
- 今日估算只覆盖这台 Mac 上 `~/.codex` 中能找到的会话。

显示值是按公开单价计算的 **本地估算**，不是供应商最终账单。套餐折扣、赠送额度、调价、失败或重试请求、服务端搜索费用等都可能造成差异。

## 独立通知工具

[notify-macos](notify-macos/) 是同一仓库里的独立原型 `Codex Lens Notify`，与主应用分开编译、运行和授权。它目前是菜单栏服务原型：读取完成事件并按设置播放声音、显示应用内卡片、发送 macOS 通知或转发 Bark／ntfy；设置窗口、正式应用包与签名尚未完成。它通过本地 Swift Package 依赖主仓库的 `CodexLensCore`，与主应用共用日志解析、定价、数据模型和最近用时的线性扫描实现，不再保留源码副本。

主应用不会启动它。构建与测试命令：

```bash
swift test --package-path notify-macos
swift build --package-path notify-macos -c release
```

## 隐私与权限

| 权限或数据 | 用途 |
| --- | --- |
| 辅助功能 | 定位 Codex 窗口、原生状态与可选底栏锚点；不代替用户输入或点击 |
| `~/.codex/sessions` 只读 | 增量读取用时、token、费用和轮次状态 |
| 自定义图标图片（可选） | 仅在用户主动选择后读取，裁成 PNG 保存到本机 Application Support，并用于运行时 Dock 图标 |

主应用没有遥测、分析 SDK、账号系统、云端数据库、音频、系统通知或手机推送代码。旧版本留下的通知偏好与钥匙串条目不会被主动删除；独立通知工具继续负责它们。

## 性能记录

本次在包含 7 个 rollout、约 109 MiB 本机历史的 Mac 上复测：

- 旧实现的冷启动在启动后 12 秒仍接近满载，CPU 时间已累计约 11.8 秒；采样主要落在逐行从大块 `Data` 头部搬移内容。
- 新实现改为固定 1 MiB 缓冲、线性分帧，只对少量相关事件做 JSON 解码，并复用缓冲区；v0.4.2 又复用 ISO／日期格式器、用原生字节搜索筛选事件，并避免每秒重读未变化的会话索引。在约 111.7 MiB 历史下，主扫描累计 CPU 约 0.71 秒，约 1 秒内完成，随后回到近零空闲水平。
- headless 稳定后的物理内存足迹约 36–38 MB；两块透明 Liquid Glass 胶囊与纯文字回退标签可见时约 45–46 MB，普通启动前 5 秒累计 CPU 约 1.04–1.14 秒。固定模式每秒只缓存读取一次标题栏会话名；正常打开设置页时，系统会按需加载更多 UI 资源，活动监视器的 RSS 也会包含共享框架和缓存页。

## 架构

```text
~/.codex/sessions/*.jsonl   +   CGWindow 窗口边界
          │ 只读、增量、线性扫描             │
          ▼                                ▼
SessionMonitor ──► TurnRecord / 今日汇总   AXSnapshot（可选 AX 控件锚点）
          │                                │
          └──────────────┬─────────────────┘
                         ▼
                 OverlayController
         固定计时／上一轮结果／今日估算／可选底栏标签
```

共享核心位于 `Sources/CodexLensCore/`，同时供主应用和独立通知工具链接：

- `Sources/CodexLensCore/SessionMonitor.swift`：增量日志读取、线性分帧、轮次与今日汇总。
- `Sources/CodexLensCore/Pricing.swift`：DeepSeek Flash／Pro 峰谷估算。
- `Sources/CodexLensCore/Models.swift`：token、轮次、完成事件与格式化。
- `Sources/CodexLensCore/Geometry.swift`：辅助功能锚点与通知卡片共享的矩形类型。

主应用只包含平台界面与伴随逻辑：

- `Sources/CodexLens/AXBridge.swift`：只读辅助功能定位；固定模式不依赖周期全树扫描。
- `Sources/CodexLens/OverlayController.swift`：固定透明面板、完成结果与今日估算。
- `Sources/CodexLens/LensChrome.swift`：原生玻璃窗口、叠加胶囊及 SwiftUI 玻璃材质的版本化封装与回退。
- `Sources/CodexLens/AppSettings.swift`：只保存显示位置和开关，不包含通知凭据。
- `Sources/CodexLens/SettingsWindow.swift`：专注版 SwiftUI 设置窗口。
- `Sources/CodexLens/ThemePalette.swift`：主题预设、hex 转换与深色派生。
- `Sources/CodexLens/AppIconStore.swift`：自定义图标规范化、保存、运行时应用与恢复。
- `plugin/codex-lens/`：官方格式的 Codex 插件入口、技能与图标。
- `notify-macos/`：独立通知工具原型。

## 当前限制与后续

- 继续在真实 Mac 上校准多显示器、全屏、浅色主题、启动台／程序坞遮挡、缩放和连续多轮切换。
- 当前先把 Mac 体验完整做好；Windows 等平台在 Mac 稳定后再复用共享核心推进。
- 为独立通知工具补齐自己的设置、应用包、签名和发布流程。
- 若未来 Codex 正式支持宿主 MCP Apps 画布，再评估把查询和轻量卡片迁入官方插件；常驻计时仍以当前原生薄层为基线。
- 正式分发需要 Developer ID 签名、公证、更新机制及完整安装教程；目前预览包不应冒充官方 Codex 插件。

欢迎通过 GitHub Issues 报告 Codex 版本、macOS 版本、缩放比例与复现步骤。**请勿上传包含私人对话的会话日志、Bark 地址或访问令牌。**

## License

MIT。见 [LICENSE](LICENSE)。
