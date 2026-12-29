# Codex Lens Notify（独立通知工具）

这是与计时／费用主应用同仓库、独立编译和运行的提醒原型。主应用不包含这里的通知实现，也不会启动它。

当前菜单栏服务会增量读取 `~/.codex/sessions` 的轮次完成事件，按设置播放声音、显示应用内卡片、发送 macOS 系统通知，并在配置后转发到 Bark／ntfy。声音、系统通知和应用内卡片可在菜单栏分别开关。

```bash
swift test --package-path notify-macos
swift build --package-path notify-macos -c release
```

请求编码、Bark 设备 Key 解析和 ntfy 请求头已有自动化测试。日志读取、定价、数据模型与共享矩形类型直接链接主仓库的 `CodexLensCore`，因此通知工具也使用复用缓冲的线性扫描，不再维护旧副本。它还没有独立设置窗口、正式 `.app`、签名、公证或发布包。
