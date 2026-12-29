---
name: codex-lens
description: Use when the user asks about Codex Lens, today's local estimated Codex spend or tokens, why the elapsed-time or per-reply cost overlay is missing, completion sounds, macOS notifications, persistent popups, or Bark/ntfy pushes to iPhone and Apple Watch.
---

# Codex Lens

Codex Lens combines an official-format Codex plugin for discovery, setup guidance and local diagnostics with a native Mac companion app that draws quiet overlays beside Codex's own controls.

In the v0.2 focused build, only elapsed time, completed-reply cost/tokens and today's estimate are exposed. Alert delivery described below is source-reserved for a separate future notification tool and is dormant in the current app.

## Read local estimates

When the user asks how much this Mac has spent today or whether Codex Lens sees the current turn, run:

```bash
"/Applications/Codex Lens.app/Contents/MacOS/CodexLens" --diagnose
```

If the app is only in a downloaded build directory, use that path instead. The diagnostic output contains only window position, native status position, matched thread, footer times and today's aggregate. It does not print chat text.

Report the result as a local estimate, not an account balance or official bill. If it says Accessibility is missing, explain that overlays need 系统设置 → 隐私与安全性 → 辅助功能 permission; the diagnostic and statistics can still work without drawing overlays when launched from a trusted terminal.

## Open settings and install

To open the visible settings window:

```bash
open -a "Codex Lens"
```

The companion is a universal Mac app for macOS 13+. Download it from the repository's GitHub Releases, unzip it, place `Codex Lens.app` in Applications, and open it once. It is currently ad-hoc signed and not notarized, so explain the one-time Finder right-click → Open step if Gatekeeper blocks it.

Do not claim the companion can be embedded into Codex's native message toolbar. It uses read-only macOS Accessibility positions and click-through overlay windows because Codex has no public footer slot.

## Notifications and phone or watch pushes

- Built-in sounds: 清脆·叮, 柔和·叮, 短促·嗒, 清亮·水滴, 轻弹·啵, 悠长·号角, 低沉·咚, plus a custom audio file.
- In-app popup durations include timed choices and “直到我操作”. A persistent card disappears after clicking it or using another app again.
- macOS system notifications cover background, lock screen and other foreground apps.
- Bark on iPhone is the recommended path to Apple Watch haptic reminders. The user must install Bark, allow notifications and paste their own `https://api.day.app/<key>` address in Codex Lens settings. Never invent or expose a device key.
- ntfy is the cross-platform alternative and requires the user's own Topic URL and optional token.

Only guide or test after the user supplies their own address. A remote notification contains the fixed completion title, shortened thread title, elapsed time, estimated cost and token count; it does not send chat bodies.

## Privacy and accuracy

The companion reads local `~/.codex/sessions/**/*.jsonl` without writing Codex logs and has no telemetry. Costs use local token usage and DeepSeek peak/off-peak public rates; label them as estimates. Never present them as reconciled account charges.
