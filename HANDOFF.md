# Codex Lens 开发交接

> 更新时间：2026-12-29。接手时先读本文件、README，再以最新提交、测试和已安装应用的实际行为为准。上一版交接基线为 `aacc6a7`，当前发布版本为 v0.8.0。

## 一、产品边界

- 最终优先级是 Codex Mac 客户端里的 **实时用时和费用**。
- 按下回车后显示本轮已经等待多久；每轮结束稳定保留 `上一轮 ¥… · … tokens`，下一轮开始切回计时。
- 默认 **窗口固定位置**，放在标题栏中、今日估算左侧。Codex 在“正在思考／正在执行／命令已运行”之间切换时，固定计时不跟随瞬态控件，不移动、不闪烁、不重叠。
- 今日估算在标题栏右侧；可选位置仍保留“状态右侧”“状态下方”与水平、垂直微调。
- 主应用不播放声音、不显示完成弹窗、不请求系统通知、不读取 Bark/ntfy 凭据。这些只属于 `notify-macos/`，除非用户明确改变方向，不要放回主 target。
- 坚持 Mac 优先、本地只读日志、低资源、不改 Codex 应用包或签名。
- 用户计划以后扩展到 Windows 等平台，但明确要求先把 Mac 体验做好；当前不要把工程时间分给其他平台。

## 二、v0.4.1–v0.8.0 已完成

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

### v0.4.3 Liquid Glass 界面

- 新增 `Sources/CodexLens/LensChrome.swift`。设置窗口在 macOS 26+ 以 `NSGlassEffectView`（regular、28 pt 圆角、深青色 tint）作为根背景，macOS 13–15 回退到 `NSVisualEffectView`（hudWindow + behindWindow）；SwiftUI 卡片在 26+ 使用 `.glassEffect(.regular.tint(...).interactive(...))`，旧系统回退到 `ultraThinMaterial`、渐变描边与原生 bordered 按钮。
- 主应用玻璃按钮在 macOS 26+ 使用系统 `.glass`／`.glassProminent`；标题状态、图标、费用 token、显示设置和说明卡片都改成不同透明度的玻璃层，整体使用深青色环境光、薄荷绿与浅蓝数字强调。
- 系统原生分段选择器在玻璃底上曾出现白底白字，因此位置选择改为自绘三态玻璃胶囊，并带 `isSelected` 辅助功能特征。原生滑杆保留步进与辅助功能 Increment／Decrement，但放进深色玻璃滑槽以压低刻度眩光。
- 计时、上一轮结果、今日估算与底栏标签的窗口尺寸、锚点和鼠标穿透逻辑没有改变；内容视图改成系统玻璃胶囊。macOS 26+ 使用 11 pt 圆角的 `NSGlassEffectView`，旧系统使用带淡描边的 `NSVisualEffectView`；文字改为更高对比的白色、薄荷绿和浅蓝。
- macOS 27.2 实机 CUA 复查：设置页完整玻璃窗口、交通灯、按钮、卡片和说明区排版正常；真实点击“状态右侧”会更新并持久化 `timerPlacement=inline`，再点回“固定位置”；滑杆 Increment／Decrement 能写回并恢复 0；测试后已清理临时偏好并保留 `didShowSettingsV1=1`。截图保存于 `docs/assets/ui-glass-settings.jpg`。
- 合成活动轮次下计时玻璃胶囊与今日估算胶囊分别宽 111／188 pt，固定在各自锚点，间隔清晰；合成完成态结果条宽 188 pt，`上一轮 ¥0.18 · 8.87M tokens` 完整显示且与今日估算间距约 42 pt。旧系统回退路径已通过 macOS 13 部署目标编译，尚未在旧 macOS 实机做视觉验收。
- 安装后的 v0.4.3 普通冷启动前 5 秒累计 CPU 约 0.91 秒，两块玻璃胶囊可见时 footprint 约 41 MB，比无玻璃 headless 基线多约 3 MB；没有引入轮询或新的后台进程，旧设置与辅助功能授权保持有效。

### v0.4.4 滑动玻璃与胶囊覆盖修复

- 位置选择器的选中高亮改为一块共享的 `matchedGeometryEffect` 胶囊，在三个选项之间以 response 0.34、damping 0.78 的弹簧动画移动，选中文字使用明确的白色高对比。
- 尝试过在 macOS 26 把选中指示片放进 `GlassEffectContainer` 并使用 `.glassEffect`／`.glassEffectID`；实测系统会把玻璃后代提升到按钮文字之上，导致选中文字发灰甚至不可见。定稿保留下方自绘的深青绿玻璃渐变、顶部高光、渐变描边与投影；卡片、窗口和按钮仍使用系统原生玻璃。
- 标题栏玻璃未完全覆盖的根因已修复：旧实现把 `NSTextField` 的固有 14 pt 高度同时约束到 holder 上下边，Auto Layout 因而把真正的 `NSPanel`／`NSGlassEffectView` 压缩到 14 pt，而业务布局仍按 22 pt 计算。现在只约束 `centerY` 与左右，窗口保持完整 22 pt。
- 实机 `CGWindowList` 复查：今日估算与上一轮结果窗口均为 `188×22`；截图见 `docs/assets/ui-glass-hud.jpg` 与 `docs/assets/ui-glass-receipt.jpg`，胶囊圆角、上下留白与文字覆盖完整。设置页最新截图为 `docs/assets/ui-glass-settings.jpg`。
- 真实 CUA 点击“状态右侧”再回“固定位置”可正常持久化与恢复，选中辅助功能特征为 `selected`；滑杆 Increment／Decrement 仍能写回并恢复。临时偏好已清理，真实用户配置未改变。

### v0.4.5 居中、固定轨道弹簧与新图标

> v0.4.5 的棱镜实验图标已被用户否决，并在 v0.4.6 撤回；以下保留实现历史，当前图标行为以 v0.4.6 为准。

- 叠加文字仍有左偏的根因是 `NSTextField` 虽设置了 `alignment = .center`，但 attributed string 没嵌入段落样式；水平 leading／trailing 拉伸后字形从标签原点左绘。截图实测旧计时胶囊宽 200 px，文字左侧约 21 px、右侧约 42 px。现在只约束 `centerX`、`centerY`，保留标签固有宽度；实测修复后计时文字左右留白为 32／31–32 px（阈值 12–25），误差不超过 1 个 Retina 像素；结果条两侧同样约 31 px。
- 选择器不再使用跨分支 `matchedGeometryEffect`。三项固定为 96 pt 宽、3 pt 间距，同一块玻璃指示片直接按 `index × 99 pt` 偏移，使用 response 0.42、damping 0.80、blend 0.16 的弹簧。连续点击会从当前 presentation 位置重新定向；文字位于指示片上层，不会出现 GlassEffectContainer 的 z-order 覆盖。
- 用户明确要求图标不再像“表”，并去掉底部长条；随后又明确要求不使用货币符号。定稿中央是一枚多切面液态玻璃棱镜，呼应 Lens 品牌并抽象表达费用与价值；未闭合进度环表示用时，缺口中的三颗玻璃珠子从薄荷绿过渡到浅蓝表示 token 流入／输出。图标不包含货币符号、时钟指针或底部横条。
- 图标源为 `Resources/AppIcon.svg`，`scripts/build-icon.sh` 用 `qlmanage` 渲染 1024 px 透明 PNG，再经 `sips` 生成 16–1024 px iconset，最后用 `iconutil` 输出 `Resources/AppIcon.icns`。1024、128、32、16 px 都已目检；README 预览图位于 `docs/assets/app-icon-glass.png`。
- 最新居中截图：`docs/assets/ui-glass-timer.jpg`、`docs/assets/ui-glass-receipt.jpg`。最新版本号 v0.4.5、build 17。用户要求“每个会话显示不同内容”的改动明确后置，本轮没有改其数据逻辑。
- 安装版 v0.4.5 普通启动前 5 秒累计 CPU 约 0.94 秒，两块玻璃胶囊可见时 footprint 约 41 MB；新图标 `.icns` 已随 `/Applications/Codex Lens.app` 替换并核对 SHA-256 一致。

### v0.4.6 恢复原始图标与候选稿

- 用户明确表示 v0.4.5 的玻璃棱镜图标不好看，要求恢复最初图标，也可另行提供候选供选择。已从提交 `4d419a2` 恢复原始 `Resources/AppIcon.svg` 与 `Resources/AppIcon.icns`；恢复后的 `.icns` SHA-256 为 `ca053edaaf760a16b4fd5ff5b02fc878d937ccdef376f3e1566f60d99f753599`。
- v0.4.5 已完成的文字居中、固定轨道弹簧和 Liquid Glass 设置页全部保留；只撤回图标，不影响其他功能。
- 候选稿只保存在被忽略的 `work/icon-concepts/`，不会擅自替换主图标：A 原始版；B 原版去底栏并居中；C 液态玻璃计时；D 透镜光球。对照图为 `work/icon-concepts/contact-sheet.png`，各候选 SVG 与 1024 px PNG 同目录。
- 用户选定候选前，发布与安装版保持 A 原始版。README 使用 `docs/assets/app-icon-original.png`；v0.4.5 的实验预览图已从仓库候选外文档移除。

### v0.5.0 顶部纯文字／玻璃模式、原生控件与 B 图标

> “每个会话顶部显示不同内容”已在 v0.6.0 完成；以下保留 v0.5.0 当时的状态记录。

- `AppSettings` 新增 `overlayGlassBackgroundEnabled`（UserDefaults 同名键，默认 `true`）。设置页在总叠加开关下提供“显示玻璃胶囊背景”原生开关；关闭后时间、上一轮、今日估算和底栏标签统一隐藏底板，只绘制带轻微阴影的文字。CUA 实际切换为 off 后确认偏好写为 `0`，无背景窗口仍保持 `188×22` 布局并只显示文字。
- 玻璃模式不再使用偏灰的 regular tint。macOS 26+ 改用 `NSGlassEffectView.style = .clear` 与轻微冷青 tint；新增 `LensOverlayChromeView` 在运行时切换玻璃／纯文字视图，`OverlayGlassFinishView` 绘制顶部白→透明→浅蓝反射、渐变描边和一条克制高光。新截图见 `docs/assets/ui-glass-hud.jpg`。
- 系统开关与滑杆移除绿色 override，改用 macOS 原生蓝色 Liquid Glass 外观；滑杆由带密集刻度的 `step: 1` 改为无刻度连续滑轨。Binding 仍将偏移量量化到整数，避免 SwiftUI 初始化时写入 `0.48671875` 一类小数；启动后读取确认 `timerOffsetX` 保持未写入，AX 初始值准确为 0。
- 删除设置页已废弃的“主应用只负责时间与费用／Notify”说明卡。底部“重新检测权限／重置旧授权”改用 15 pt 连续圆角、30 pt 高的交互式玻璃胶囊，与窗口和其他胶囊统一；滑杆不再放进深色方槽。窗口内容高度调整为 680 pt，底部胶囊完整可见。
- 用户选定候选 **B · 原版去底栏**。`Resources/AppIcon.svg` 现为 B，移除底部横向状态条并把原表盘居中；`.icns` 重建后 SHA-256 为 `a0a8bb7dbfa5754e4bfc7e307b42cafb99f1fb553e21b036fc9671f65ff409d3`。`docs/assets/app-icon.png` 为 B 预览，候选对照图仍保留在 `work/icon-concepts/`。
- 最新设置页截图为 `docs/assets/ui-glass-settings.jpg`：包含纯文字／玻璃底板开关，开关与滑杆为系统原生蓝色，废弃说明卡已消失，底部按钮为一致胶囊圆角。
- “每个会话顶部显示不同内容”仍未实现；用户明确把它放在本轮 UI 修复之后。
- v0.5.0 安装版普通启动前 5 秒累计 CPU 约 1.04–1.07 秒；两块 clear glass 胶囊及可切换纯文字标签可见时 footprint 约 46 MB，空闲后回落到约 0.4% 以下。相较 v0.4.6 的 41 MB／0.94 秒增加约 5 MB 与 0.1 CPU 秒，来自 clear glass 与双显示模式，仍远低于旧版启动 12 秒满载。

### v0.6.0 按对话隔离上一轮结果与最后用时

- 旧固定模式不扫描 AX，只选 `updatedAt` 最新的线程；切到没有新日志的旧对话会继续显示另一个对话的结果。现在 `AXBridge.conversationTitle(pid:)` 只沿标题栏路径做有界 DFS（深度 24、最多检查 600 个节点、只进入接触窗口顶部 64 pt 的节点），读取当前会话名；实测返回 `codex时间金钱插件2`，与完整 snapshot 的 title 一致，不进入消息正文。
- `AppDelegate` 固定模式在 Codex 前台时每秒读取一次轻量标题并记住最后一次有效标题；标题无关或 Codex 不在前台时不会误扫整棵树。`SessionMonitor` 支持可注入 `titleIndexURL`，精确按会话标题选线程；明确给出标题却找不到映射时返回 `nil`，不再回退到另一个最近线程。无标题兼容路径才使用最近线程。
- 今日估算继续调用 `totalsForToday()`，因此始终汇总所有本机对话；上一轮费用、token、用时则取当前选中线程的 `completedTurns.last`。
- 上一轮结果新增 `用时 …`，来源为日志的 `duration_ms`（缺失时由开始／完成时间计算）。结果条示例为 `上一轮 ¥0.18 · 8.87M tokens · 用时 1分钟`。
- 固定标题栏胶囊由“固定左边缘”改为固定中心 `window.maxX - 450`；计时与更宽的结果条围绕同一中心展开。测试窗口宽 1280 pt 时：结果条宽 260 pt、起点 x=847、中心 x=977；今日估算宽 188 pt、起点 x=1157，两者尚有约 50 pt 间隙，不重叠。
- 主测试增至 9 项：新增两个带标题的合成线程，验证选择 Alpha 时取 1,000 tokens／100 秒、选择 Beta 时取 2,000 tokens／240 秒、未知标题返回 `nil`，同时今日总 tokens 仍为两者之和 3,000。
- 隔离实机切换验证：第一对话的结果条为 `上一轮 ¥0.18 · 8.87M tokens · 用时 1分钟`，切到第二个对话后变成 `上一轮 ¥2.00 · 2.00M tokens · 用时 2分5秒`；同一时刻今日估算仍汇总两者，显示约 `¥2.18 · 10.87M tokens`。截图见 `docs/assets/ui-glass-receipt.jpg` 与 `docs/assets/ui-glass-receipt-other.jpg`。
- 首次找到会话标题控件后缓存 AXUIElement；后续 tick 只读一次标题值，缓存失效时才重新做有界查找。安装版 v0.6.0 启动前 5 秒累计 CPU 约 1.08 秒，两块玻璃胶囊可见时 footprint 约 45 MB；前台每秒标题缓存读取后的自身进程约 0.6–0.8% CPU（当前真实对话也在持续写入新日志，包含增量解析成本）。

### v0.7.0 单位显示、主题色、玻璃透明度与自定义图标

- **单位显示**：`LensFormat` 新增 `tokens(_:style:)`、`cost(_:unit:)`、`duration(_:style:)`。Token 可选 `K/M`（默认）、`万/亿`、带千分位的完整数字；费用可选 `¥`（默认）或 `CNY` 前缀，不换算币种；上一轮用时可选中文（默认）或 `mm:ss`／`h:mm:ss`。设置页概览、顶部计时、上一轮、底栏标签和行内费用全部同步。
- 系统 `.menu` Picker 在玻璃窗口上再次出现白底白字，最终使用原生 `Menu` + 自定义文字触发器；只保留系统下拉箭头，可读性在激活与未激活状态都正常。
- **主题色**：新增 `ThemePalette`，持久化 `themeHex`，默认 `#8CF0C2`。预设为薄荷、海蓝、紫罗兰、珊瑚、柠檬、樱粉、无色；SwiftUI `ColorPicker` 可任选颜色。设置页标题图标、概览金额、状态点、环境光、选中指示片、玻璃 tint、按钮描边以及顶部计时数字、费用、行内与今日估算的费用都同步主题色。无色 (`#F2F5F5`) 会使用中性深色选中文字保证对比度。
- **玻璃透明度**：新增 `glassTransparency`，范围 0–100%，默认 35%。滑杆为无刻度连续轨道、以 5% 量化。`SettingsWindowController` 订阅设置并实时修改 `NSGlassEffectView.tintColor`；顶部 clear glass 胶囊同步调整 tint 与 `OverlayGlassFinishView` 的反射、描边和高光 strength。
- **自定义图标**：新增 `AppIconStore`。选择任意图片后居中 aspect-fill 裁切到 1024 px 透明圆角画布，保存为 `~/Library/Application Support/Codex Lens/custom-icon.png`，立即设置 `NSApplication.applicationIconImage`，下次启动自动恢复；恢复默认会删除自定义文件并重载应用包内 B 图标。应用包和 Finder 中的内置图标不被修改。
- 新增两张实机外观截图：`docs/assets/ui-glass-settings.jpg`（默认薄荷）与 `docs/assets/ui-glass-theme-blue.jpg`；无色主题截图为 `docs/assets/ui-glass-theme-clear.jpg`。
- 测试增至主应用 11 项：新增单位格式、设置持久化、主题 hex／无色识别，以及任意图片转 1024 px 透明圆角 PNG 的测试。CUA 实测“海蓝”切换后标题图标、金额、状态点与卡片染色同步改变；透明度从 35% 调到 45% 后实时写入；无色主题显示中性灰玻璃和可读文字。
- 无自定义图标时不再主动解码内置 `.icns`，避免无意义的启动内存占用；只有存在自定义 PNG 时才替换运行时 Dock 图标。安装版 v0.7.0 两块玻璃胶囊可见时 footprint 约 46 MB，普通启动前 5 秒累计 CPU 约 1.09 秒。

### v0.8.0 直接输入偏移、长信息单行布局与对话累计

- 左右／上下偏移右侧的静态 `+0 pt` 改为 `OffsetNumberInput` 可编辑玻璃胶囊。聚焦时自动去掉正号并全选，回车或失焦提交；`OffsetInputParser` 接受正负整数与小数、四舍五入、限制到滑杆范围，非法输入恢复原值。CUA 实机输入 `25` 后，输入框变 `+25`、对应滑杆同步为 25。
- 设置页新增“对话累计”卡。`ThreadState.totalUsage` 汇总该线程全部轮次（包含进行中已写入 usage），`SessionMonitor.conversationSummaries()` 过滤零用量并按更新时间倒序；每行显示标题、累计费用与总 token，当前线程带主题色圆点和“当前对话”。费用与 Token 遵循用户单位选项。
- 曾尝试自动换成两行以解决长文本重叠，实机后用用户反馈否决：关闭玻璃背景时两行更乱。定稿始终单行：默认中心位置能容纳就保持原位；与今日估算会相撞时只向左平移，令 `primary.maxX + 12 == hud.minX`。
- 使用 `CNY + 完整 Token + 时钟用时 + 紫罗兰主题 + 关闭玻璃背景` 合成数据复测：今日估算窗口 `249×22 @ x=1096,y=125`；上一轮 `310×22 @ x=774,y=125`，两者右端间隙恰好 12 pt，不换行、不重叠。截图 `docs/assets/ui-glass-conversations-inputs.jpg` 为数字输入框与对话累计列表实机画面。
- 测试增至 12 项：新增直接输入的 signed/round/clamp/invalid 测试；双边映射测试同时覆盖每个线程累计费用、token 与全局汇总一致。
- 安装版 v0.8.0 两块玻璃胶囊可见时 footprint 约 46 MB，普通启动前 5 秒累计 CPU 约 1.13–1.14 秒。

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
| `Sources/CodexLens/LensChrome.swift` | Liquid Glass 窗口／完整 22 pt 胶囊、SwiftUI 玻璃表面与旧系统回退 |
| `Sources/CodexLens/ThemePalette.swift` | 主题色预设、hex 转换与深色派生 |
| `Sources/CodexLens/AppIconStore.swift` | 自定义图标选择、居中圆角规范化、持久化与应用／恢复 |
| `Sources/CodexLens/AppSettings.swift` | 只持久化显示开关、位置和偏移 |
| `Sources/CodexLens/SettingsWindow.swift` | 专注版设置；无提醒、推送、音频 UI |
| `Sources/CodexLens/AXBridge.swift` | 只读辅助功能定位，供非固定位置与可选底栏使用 |
| `Tests/CodexLensTests/CoreTests.swift` | 定价、格式、增量轮次、部分行、大历史性能、设置持久化 |
| `notify-macos/` | 独立通知原型及独立测试 |
| `plugin/codex-lens/` | Codex 查询／诊断入口 |
| `scripts/build-app.sh` | universal release、ad-hoc 稳定标识签名、zip 与 SHA-256 |
| `Resources/AppIcon.svg`、`scripts/build-icon.sh` | Liquid Glass 图标矢量源与 16–1024 px `.icns` 重建脚本 |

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
