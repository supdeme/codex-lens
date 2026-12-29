# Codex Lens 开发交接

> 交接日期：2026-12-29。新对话中的助手请先读本文件，再读 README；实际行为以 `main` 最新提交、测试和已安装的 `/Applications/Codex Lens.app` 为准。

## 一、项目目标与最新决策

用户的最终优先级是 **Codex Mac 客户端里的实时用时和费用显示**。

- 按下回车后，在本轮运行期间持续显示已经等待多久。
- 每轮结束后，必须稳定显示这一轮的估算价格和 token，不能因为“正在思考／正在执行”控件切换、长对话或滚动而消失。
- 计时默认使用 **窗口固定位置**，不再贴着状态控件；当前固定在标题栏中、今日估算左边的空白区。
- 可选位置仍有“状态右侧”“状态下方”，并提供水平、垂直微调。
- 今日估算显示在标题栏右侧。
- 通知提醒已经不再属于主应用：当前主应用不响铃、不弹窗、不发系统通知、不推手机。通知功能放到同仓库 `notify-macos/`，后续作为独立 `Codex Lens Notify` 继续开发。
- 所有项目与后续应用都计划放在同一个 GitHub 仓库：<https://github.com/supdeme/codex-lens>。

最新发布是 `v0.4.0`（Prerelease）：<https://github.com/supdeme/codex-lens/releases/tag/v0.4.0>。

## 二、当前已经实现

### 主应用 Codex Lens

- 原生 macOS 菜单栏伴随应用，不是官方 Codex 插件；不修改 Codex 应用包或签名。
- Swift 源码在 `Sources/CodexLens/`，当前 universal（arm64 + x86_64），最低 macOS 13。
- 只读 `$HOME/.codex/sessions/YYYY/MM/DD/rollout-*.jsonl`，增量解析 `task_started`、`task_complete`、`token_usage_record`。
- 用日志里的 `started_at` 计算本轮用时，不依赖状态控件是否还在。
- 状态切换时固定位置不闪、不移动；窗口拖动时通过全局鼠标事件跟随，松手停止。
- 每轮结束在固定位置显示 `上一轮 ¥0.xxxx · x.xxM tokens`，保留到下一轮开始。这是保证可见的主要费用结果。
- 原生回答底栏恰好可被辅助功能定位时，仍可附加行内费用；但这不是每轮结果能否显示的必要条件。
- DeepSeek Flash／Pro 按北京时间峰谷价估算；估算不是供应商最终账单。
- 今日估算汇总所有本机会话中今天的 `token_usage_record`。

### 独立通知源码 Codex Lens Notify

- 位于 `notify-macos/`，有独立 `Package.swift` 和 `main.swift`。
- `swift build --package-path notify-macos -c release` 已验证通过。
- 菜单栏服务原型：监听轮次完成，按保存的开关注册声音、系统通知、应用内卡片和 Bark/ntfy。
- 目前是拆分后的第一阶段源码，还没有自己的完整设置窗口、正式 `.app`、签名、安装包或发布。主应用不会启动它。
- 告警实现与共享代码目前有一部分是从主应用复制出来的副本，后续应抽成共享 Swift Package target，避免双份维护。

### 插件入口

- `plugin/codex-lens/` 是官方格式的 Codex 插件清单、图标和 `codex-lens` 技能源码，目前主要做本地诊断、安装/配置引导。
- 还没有提交到官方 Hub。正式提交需要补齐上架文案、权限披露、公证后的安装包和 Hub 规则核对。

## 三、关键文件

| 文件 | 责任 |
| --- | --- |
| `Sources/CodexLens/AppDelegate.swift` | 菜单栏生命周期、1 秒节拍、当前线程选择、叠加层调度 |
| `Sources/CodexLens/SessionMonitor.swift` | 只读增量解析日志、聚合每轮 token/费用/时间、完成事件 |
| `Sources/CodexLens/Pricing.swift` | DeepSeek 峰谷价与费用估算 |
| `Sources/CodexLens/OverlayController.swift` | 固定计时、上一轮结果、今日估算、原生底栏费用薄层 |
| `Sources/CodexLens/AppSettings.swift` | UserDefaults 设置；钥匙串中的通知凭据仍保留但主应用不触发通知 |
| `Sources/CodexLens/SettingsWindow.swift` | 当前专注版设置；通知卡片已从界面移除 |
| `Sources/CodexLens/NotificationPresenter.swift` | 旧通知卡片实现；主应用当前不调用 |
| `Sources/CodexLens/SystemNotifier.swift`、`RemoteNotifier.swift`、`SoundPlayer` | 旧通知实现，留给独立工具迁移/清理 |
| `notify-macos/` | 拆分出的独立通知原型 |
| `Tests/CodexLensTests/CoreTests.swift` | 7 项核心测试 |
| `scripts/build-app.sh` | universal release 构建、临时签名、zip |

## 四、构建与验证

```bash
cd /Users/yangziyou/Documents/Codex/2026-12-28/new-chat-4/codex-lens
swift test                         # 最近一次：7 tests, 0 failures
./scripts/build-app.sh             # dist/Codex Lens.app + universal zip
swift build --package-path notify-macos -c release
"/Applications/Codex Lens.app/Contents/MacOS/CodexLens" --diagnose
```

当前打包脚本用 ad-hoc 签名，但指定要求为稳定的 `identifier "com.supdeme.codexlens"`，避免每次重编都使辅助功能授权失效。安装位置固定为 `/Applications/Codex Lens.app`。这是预览方案，正式分发应换成 Developer ID 签名与 Apple 公证。

## 五、已知问题与下一步优先级

1. **先做冷启动性能。** v0.4.0 稳定空闲后实测 CPU 约 0.4%–1.1%，内存约 180 MB；但应用刚启动的前若干秒 CPU 仍会很高，活动监视器累计平均值不会立刻下降。优先用 Instruments/`sample` 查清是 Swift framework 冷加载、设置页首次 SwiftUI 布局还是其他初始化，并争取让常驻程序冷启动也保持低占用。
2. **验证 v0.4.0 实机行为。** 完全退出重开，确认：实时计时只在固定标题栏位置增长；长状态不重叠；拖动跟手；启动台/程序坞会盖住计时；每轮完成能从计时切到“上一轮价格”，下一轮恢复计时。
3. **彻底清除主应用的旧通知代码。** 当前用 `backgroundAlertsEnabled = false` 停用，旧文件仍编译进主 target。完成迁移后从主 target 删除声音、弹窗、系统通知、Bark/ntfy 字段和设置死代码，减小二进制与启动成本。
4. **把通知源码做成真正独立应用。** 给 `Codex Lens Notify` 增加完整设置窗口、Bark 配对教程、测试按钮、稳定的更新/权限流程，再做 `.app`、签名和发布。
5. **抽取共享核心。** `Models`、`Pricing`、`SessionMonitor` 目前在两个 target 中是副本；抽成共享 target，并确保仍可跨平台移植。
6. **费用准确性。** 现在只按 DeepSeek Flash/Pro 公开单价估算，缓存输入按 input 子集计算；以后应核对实际账单、不同模型路由、失败/重试 usage 和峰谷边界。
7. **访问方式。** 固定模式依赖日志与 CGWindow 位置，不依赖 Codex ChatGPT.app 内部的易变界面元素；可选的右侧/下方模式仍依赖辅助功能树，长对话时可能昂贵且不稳定，不要再把它变回默认。
8. **正式分发。** 申请 Developer ID、公证、自动更新；补全 Hub 介绍、截图、权限说明、隐私与安装教程。Bark/Apple Watch 尚未用真实设备完成端到端验证。

## 六、给下一位助手的建议

- 先运行 `git status`、`swift test` 和 `git log --oneline -10` 确认工作区。
- 不要重新加入主应用的响铃、弹窗或推送，除非用户明确改变优先级；这些属于 `notify-macos/`。
- 不要把完整辅助功能树扫描放回 1 秒定时器、后台线程或每个鼠标事件；历史实测会把一个核心打满。
- 修改计时定位时先保证“窗口固定”，再考虑跟随状态的装饰模式。
- 每次发布继续更新版本号、README、GitHub Release，并保留安装包 SHA-256。

