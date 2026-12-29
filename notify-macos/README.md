# Codex Lens Notify（独立通知工具）

这是从主应用拆出的独立通知模块，与计时/费用应用同仓库、分开编译和运行。主应用 `Codex Lens` 不再响铃、弹窗或发送手机推送。

当前拆分版是菜单栏服务：读取 `~/.codex/sessions` 的轮次完成事件，按原设置播放声音、显示应用内卡片、发送 macOS 系统通知，并在配置后推送到 Bark／ntfy。菜单栏图标可分别开关声音、系统通知和应用内卡片。

构建：

```bash
swift build --package-path notify-macos -c release
```

这是拆分的第一阶段源码；后续为它增加独立设置窗口、签名和正式安装包。
