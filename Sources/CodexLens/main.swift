import AppKit
import CodexLensCore

if CommandLine.arguments.contains("--diagnose") {
    let monitor = SessionMonitor()
    if let codex = NSRunningApplication.runningApplications(withBundleIdentifier: "com.openai.codex").first {
        print("current-title=\(AXBridge.conversationTitle(pid: codex.processIdentifier) ?? "-")")
        guard let snap = AXBridge.snapshot(pid: codex.processIdentifier) else {
            print("conversation title unavailable")
            exit(0)
        }
        print("window=\(Int(snap.window.x)),\(Int(snap.window.y)) \(Int(snap.window.width))x\(Int(snap.window.height))")
        print("title=\(snap.title ?? "-")")
        if let s = snap.liveStatus { print("status=\(snap.liveStatusText ?? "-") @ \(Int(s.x)),\(Int(s.y)) \(Int(s.width))x\(Int(s.height))") } else { print("status=-") }
        let thread = monitor.thread(matchingAXTitle: snap.title)
        print("thread=\(thread?.title ?? "-") completed=\(thread?.completedTurns.count ?? 0) active=\(thread?.activeTurn?.id ?? "-")")
        print("footer-times=\(snap.footers.map(\.time).joined(separator: ","))")
        print("turn-times=\(thread?.completedTurns.compactMap { $0.completedAt }.map(LensFormat.clock).joined(separator: ",") ?? "")")
        let totals = monitor.totalsForToday()
        print("today=\(LensFormat.cost(totals.costCNY)) \(totals.tokens) tokens")
    } else {
        print("Codex window unavailable or Accessibility permission missing")
    }
    exit(0)
}

let application = NSApplication.shared
let lensDelegate = AppDelegate()
application.delegate = lensDelegate
application.setActivationPolicy(.accessory)
application.run()
