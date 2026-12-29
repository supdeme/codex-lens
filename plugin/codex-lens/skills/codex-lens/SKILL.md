---
name: codex-lens
description: Use when the user asks about Codex Lens, today's local estimated Codex spend or tokens, the current turn's elapsed time, or why Codex Lens's Mac timer and cost overlay is missing or misplaced.
---

# Codex Lens

Codex Lens is a lightweight native Mac menu-bar companion plus this official-format Codex plugin entry. The companion reads local session logs and places click-through timing and cost labels beside the Codex window without modifying Codex.app. This plugin entry handles discovery, setup guidance, and local diagnostics; it does not render an always-on-top overlay itself.

## Query local estimates

Run the companion's privacy-preserving diagnostic:

```bash
"/Applications/Codex Lens.app/Contents/MacOS/CodexLens" --diagnose
```

If the app only exists in a downloaded build directory, use that path instead. The output contains window geometry, native status geometry, the matched thread, footer clock anchors, and today's aggregate. It does not print chat text.

Report costs as local estimates based on DeepSeek Flash/Pro peak and off-peak public rates. Never call them an account balance or official bill.

## Explain the display boundary

- The menu-bar companion is required for the live timer, fixed per-turn receipt, today's estimate, and optional placement controls.
- Codex does not currently expose a public native slot for arbitrary third-party overlays. A skill or plugin manifest alone cannot place persistent UI over the Codex desktop window.
- Accessibility permission lets the optional inline and below-status placements read native control positions. Window-fixed timing is driven by local logs and the compositor window frame.
- If the companion is missing or the diagnostic cannot find Codex, explain how to open `Codex Lens.app` and check its status. Do not suggest editing or re-signing the Codex application.

## Installation guidance

The universal Mac build supports macOS 13 or later. Install `Codex Lens.app` in Applications and open it once. Preview builds are ad-hoc signed and not notarized; if Gatekeeper blocks the first launch, use Finder's right-click → Open after confirming the download came from this repository.

## Privacy and separate tools

The companion reads only `~/.codex/sessions/**/*.jsonl` without modifying Codex logs. It has no telemetry, account system, or cloud database. The main app does not play sounds, show completion popups, send macOS notifications, or push to a phone.

Completion alerts belong to the separate prototype under `notify-macos/` in the same repository. It is not bundled into the main app and is not launched by it; do not present it as required for timing or cost display.
