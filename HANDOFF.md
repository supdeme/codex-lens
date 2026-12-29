# Codex Lens 开发交接

> 更新时间：2026-12-29。接手时先读本文件与 README，再以最新提交、测试和已安装应用的实际行为为准。上一版交接基线为 `aacc6a7`，当前发布版本为 v0.4.2。

## 一、产品边界

- 最终优先级是 Codex Mac 客户端里的 **实时用时和费用**。
- 按下回车后显示本轮已经等待多久；每轮结束稳定保留 `上一轮 ¥… · … tokens`，下一轮开始切回计时。
- 默认 **窗口固定位置**，放在标题栏中、今日估算左侧。Codex 在“正在思考／正在执行／命令已运行”之间切换时，固定计时不跟随瞬态控件，不移动、不闪烁、不重叠。
- 今日估算在标题栏右侧；可选位置仍保留“状态右侧”“状态下方”与水平、垂直微调。
- 主应用不播放声音、不显示完成弹窗、不请求系统通知、不读取 Bark/ntfy 凭据。这些只属于 `notify-macos/`，除非用户明确改变方向，不要放回主 target。
- 坚持 Mac 优先、本地只读日志、低资源、不改 Codex 应用包或签名。

## 二、v0.4.1–v0.4.2 已完成

### 冷启动与内存

根因已经由 `sample` 和对照测试确认，不是单纯的 Swift 冷加载：

1. `SessionMonitor` 启动时同步读取全部 rollout。旧实现把整个追加块放进 `Data`，每拆一行都从头部 `removeSubrange`，造成近似二次方的内存搬移并解码所有聊天行。启动 12 秒时仍接近 100% CPU，累计约 11.8 CPU 秒。
2. 旧 `AppDelegate` 在实例化阶段创建 `SystemNotifier`、旧 presenter 等失效对象，启动即触碰 `UserNotifications`。
3. 已改为固定 1 MiB 原生缓冲的流式读取、移动索引线性分帧、只对四类相关记录做 JSON 解码，并在处理后归还有明确所有权的字符串。
4. 已移除主 target 的 `NotificationPresenter.swift`、`RemoteNotifier.swift`、`SystemNotifier.swift`；`AppSettings` 只读写显示设置，不再访问 Keychain。

同一台 Mac、同一批 7 个 rollout、约 109 MiB 历史的 headless 复测：v0.4.1 线性扫描累计 CPU 约 0.85–0.90 秒、约 1 秒后回到空闲，稳定物理内存足迹约 36–38 MB。v0.4.2 在历史增长到约 111.7 MiB 后进一步降到约 0.71 CPU 秒，足迹仍为 37–38 MB。正常显示设置页或 Codex 可见时，RSS 还会包含按需加载的 UI 资源和共享框架，不要把它与 footprint 混为一谈。

### 测试与通知拆分

- 主测试 8 项，通知测试 2 项。新增 30,000 行／约 7 MB 无关历史的性能回归：旧实现 13.15 秒，新实现约 0.06 秒。
- `notify-macos/` 已有自己的测试 target；Bark URL 解析、ntfy 头与令牌测试已经从主 target 迁入。

### 共享核心与 v0.4.2 扫描微优化

- 根包新增库产品 `CodexLensCore`，包含 `Models`、`Pricing`、`SessionMonitor` 与共享矩形 `AXRect`。主应用 target 依赖它；`notify-macos` 通过本地 Swift Package 依赖同一产品，没有第二份源码。
- 通知原型因此直接获得复用缓冲的线性扫描、增量轮次状态与一致定价；同时删除了它未使用的整份 `AXBridge` 副本，只共享通知卡片真正需要的 `AXRect`。
- 通知工具仍有自己独立的通知设置、声音、卡片和远程推送实现；主应用没有反向链接任何通知模块。
- ISO8601 与时钟格式器改为复用，日键由 Calendar 组件直接生成；相关日志筛选从 Foundation 子串查找改为 `memmem` 原生字节搜索。`session_index.jsonl` 按大小与修改时间缓存，未变化时不再每秒重读和解析。
- 这些是内部性能与维护改动，不改变界面、定价或提醒边界；随 v0.4.2 发布。

### 插件入口

`plugin/codex-lens/` 是官方格式的清单、图标与技能，用于查询本机估算、安装引导和 `--diagnose` 诊断。它 **不是** 实时窗口叠加的渲染器。

目前官方插件可打包技能、MCP 工具、钩子与资源；其中可选的 MCP Apps UI 由宿主支持情况决定，官方快速入门把该可选 UI 指向 ChatGPT。Codex Mac 客户端还没有公开的常驻原生叠加槽。因此“只安装一个纯插件，就在 Codex 客户端上始终显示任意悬浮 UI”目前不能作为已支持能力承诺；在不改 Codex 的前提下，轻量原生伴随程序仍是清晰方案。

### v0.4.1 实机验收记录

- 在 macOS 27.2、Codex 主窗口 `(130,86) 1280×820` 上安装 v0.4.1。真实运行中的本轮计时连续采样固定于 `(910,96) 99×22`，今日估算固定于 `(1136,96)`；本轮跨越多次思考／工具执行，坐标与尺寸未跳动。
- 用真实鼠标拖动事件把窗口移到 `(210,136)`：两个薄层在拖动过程中跟随，松手后落在 `x+780/y+10` 与右对齐位置；再拖回 `(130,86)` 后恢复原坐标。该脚本和合成夹具只在忽略的 `work/` 中，不提交私人日志或自动化脚本。
- 把 Codex 窗口缩到 `1100×700` 后，计时移到 `(730,96)`、今日估算移到 `(960,96)`，仍按右边界锚定且不重叠；恢复 `1280×820` 后回到 `(910,96)` 与 `(1136,96)`。
- 使用隔离的临时 HOME 与纯合成记录验证完成态：结果条在 `(910,96)` 稳定显示 `上一轮 ¥0.18 · 8.87M tokens`，三秒采样不消失；追加下一轮 `task_started` 后，同一锚点切回计时宽度。测试未写入真实 `~/.codex`，也未读取真实通知凭据。
- CUA 实际窗口截图与 AX 文本确认精简设置页布局正常，只有叠加开关、位置、微调、结果条和今日估算；旧权限仍显示“已取得权限”。系统设置授权没有被重置。
- 当前系统没有可由 `open -a Launchpad` 启动的 Launchpad.app；已验证 Codex 失去前台时薄层会隐藏，且面板层级为 `.floating`，低于 Dock／系统覆盖层。后续若系统提供可复现入口，再补一次可视遮挡截图。
- 同轮正在运行时无法等待它自行结束来验收真实完成瞬间，因此完成态使用上述隔离合成夹具；真实活动轮次验证了计时、拖动、缩放与恢复。

## 三、关键文件

| 文件 | 责任 |
| --- | --- |
| `Sources/CodexLensCore/SessionMonitor.swift` | 主应用与通知工具共用：原生只读流、线性分帧、增量解析、汇总 |
| `Sources/CodexLensCore/Pricing.swift` | 共用 DeepSeek Flash／Pro 峰谷估算 |
| `Sources/CodexLensCore/Models.swift` | 共用 token、轮次、完成事件与格式化 |
| `Sources/CodexLensCore/Geometry.swift` | 辅助功能锚点与通知卡片共享的矩形类型 |
| `Sources/CodexLens/AppDelegate.swift` | 菜单栏、1 秒节拍、线程选择、拖动跟随 |
| `Sources/CodexLens/OverlayController.swift` | 固定计时、上一轮结果、今日估算、可选底栏标签 |
| `Sources/CodexLens/AppSettings.swift` | 只持久化显示开关、位置和偏移 |
| `Sources/CodexLens/SettingsWindow.swift` | 专注版设置；无提醒、推送、音频 UI |
| `Sources/CodexLens/AXBridge.swift` | 只读辅助功能定位，供非固定位置与可选底栏使用 |
| `Tests/CodexLensTests/CoreTests.swift` | 定价、格式、增量轮次、部分行、大历史性能、设置持久化 |
| `notify-macos/` | 独立通知原型及独立测试 |
| `plugin/codex-lens/` | Codex 查询／诊断入口 |
| `scripts/build-app.sh` | universal release、ad-hoc 稳定标识签名、zip 与 SHA-256 |

## 四、构建与验收

```bash
swift test
swift test --package-path notify-macos
swift build --package-path notify-macos -c release
./scripts/build-app.sh
"/Applications/Codex Lens.app/Contents/MacOS/CodexLens" --diagnose
```

发布前检查：

- 测试全部通过，universal 二进制包含 arm64 与 x86_64。
- 冷启动分别在空历史和真实历史下看累计 CPU、空闲 CPU、footprint 与 RSS。
- 完全退出重开，确认固定计时只在标题栏位置增长；长状态变化不移动；拖动跟手；启动台／程序坞盖住叠加层；每轮结束切到“上一轮价格与 token”，下一轮恢复计时；缩放下不截断。
- 保留用户设置和既有 macOS 权限。项目当前使用稳定指定的 ad-hoc 签名，未公证；升级安装时不要随意改变 bundle id 或签名要求。

## 五、下一步优先级

1. 在真实 Mac 界面完成连续多轮、拖动、启动台、缩放、浅色主题与多显示器验收；发现视觉问题先写可复现记录再改定位。
2. 给 `notify-macos` 做独立设置、应用包、签名与发布；它仍不属于主应用。
3. 评估插件能承担的更轻入口，例如按需 MCP 查询或未来宿主正式支持的 MCP Apps 卡片；不要把未验证的宿主 UI 支持写成现有能力。
4. Developer ID、公证、更新机制、安装教程和隐私披露。申请凭据与发布账号需要用户本人参与，不要伪造签名或公证结果。

## 六、约束

- 不提交密钥、Bark 地址、ntfy 令牌、Codex 会话日志或私人聊天。
- 不把完整辅助功能树扫描放回每秒定时器、后台线程或每次鼠标事件；固定模式只读日志和窗口边界。
- 改行为先写会失败的测试，再最小实现并验证。每组改动更新 README／HANDOFF，提交并推 GitHub；发布时更新版本、zip 与 SHA-256。
