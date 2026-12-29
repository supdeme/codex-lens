import AppKit
import ApplicationServices
import CodexLensCore

struct AXFooterAnchor {
    let time: String
    let afterTimeX: CGFloat
    let midY: CGFloat
    let height: CGFloat
}

struct AXSnapshot {
    let window: AXRect
    let title: String?
    let liveStatus: AXRect?
    let liveStatusText: String?
    let footers: [AXFooterAnchor]
}

enum AXBridge {
    private struct Node {
        let role: String
        let text: String
        let frame: AXRect?
        let order: Int
    }

    private static var preparedPIDs = Set<pid_t>()
    private static var cachedConversationTitle: (pid: pid_t, element: AXUIElement)?

    static var isTrusted: Bool { AXIsProcessTrusted() }

    static func requestPermission() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    static func snapshot(pid: pid_t) -> AXSnapshot? {
        let app = preparedApplication(pid: pid)

        let windows = elements(app, kAXWindowsAttribute)
        let candidates = windows.compactMap { element -> (AXUIElement, AXRect)? in
            guard let frame = frame(element), frame.width >= 640, frame.height >= 440 else { return nil }
            return (element, frame)
        }
        guard let window = candidates.max(by: { $0.1.area < $1.1.area }) else { return nil }

        var nodes: [Node] = []
        var order = 0
        collect(window.0, depth: 0, nodes: &nodes, order: &order)

        let titleNode = nodes.first { node in
            guard node.role == "AXPopUpButton", let f = node.frame else { return false }
            return f.y >= window.1.y - 2 && f.y <= window.1.y + 58
                && f.x >= window.1.x + 130 && f.x <= window.1.x + 760
                && f.width >= 70 && f.height >= 16 && !node.text.isEmpty
        }

        let allowedStatusWords = ["正在思考", "正在运行", "正在生成", "正在处理", "正在分析", "正在搜索", "正在读取", "正在编写", "正在检查", "正在调用", "正在执行"]
        let statusCandidates = nodes.filter { node in
            guard (node.role == "AXStaticText" || node.role == "AXButton"), let f = node.frame,
                  f.width >= 24, f.height >= 10, f.width < 520, !node.text.contains("完成") else { return false }
            let activeWords = allowedStatusWords.contains(where: { node.text.hasPrefix($0) })
            // With one or more live shell tools, Codex swaps “正在思考” for a button such as
            // “命令已运行 6s”. Matching the whole button keeps us outside the complete label.
            let liveCommand = node.text.range(of: #"^(命令|工具|任务).*(已运行|运行中|执行中|正在执行)"#, options: .regularExpression) != nil
            return (activeWords || liveCommand)
                && f.x >= window.1.x + 280 && f.x <= window.1.x + 980
                && f.y >= window.1.y + 190 && f.y <= window.1.maxY - 70
        }
        let statusButtons = statusCandidates.filter { $0.role == "AXButton" }
        let status = (statusButtons.isEmpty ? statusCandidates : statusButtons).max { ($0.frame?.maxY ?? 0) < ($1.frame?.maxY ?? 0) }

        let moreNodes = nodes.filter {
            $0.role == "AXPopUpButton" && $0.text.contains("更多操作") && $0.frame != nil
        }
        let copyNodes = nodes.filter { node in
            guard node.role == "AXButton", let f = node.frame else { return false }
            return (node.text == "复制" || node.text.hasPrefix("复制 |")) && f.width >= 16 && f.width <= 45
        }
        let timeNodes = nodes.filter { node in
            guard node.role == "AXStaticText", node.text.range(of: #"^\d{1,2}:\d{2}$"#, options: .regularExpression) != nil else { return false }
            return node.frame != nil
        }

        var footers: [AXFooterAnchor] = []
        for more in moreNodes {
            guard let mf = more.frame else { continue }
            let hasCopy = copyNodes.contains { copy in
                guard let cf = copy.frame else { return false }
                return abs(cf.midY - mf.midY) <= 4 && abs(cf.x - mf.x) <= 20
            }
            guard hasCopy else { continue }
            let time = timeNodes.filter { node in
                guard let tf = node.frame else { return false }
                return abs(tf.midY - mf.midY) <= 7 && tf.x > mf.x && tf.x < mf.x + 120
            }.min { abs(($0.frame?.x ?? .greatestFiniteMagnitude) - mf.x) < abs(($1.frame?.x ?? .greatestFiniteMagnitude) - mf.x) }
            guard let time, let tf = time.frame else { continue }
            footers.append(AXFooterAnchor(time: time.text, afterTimeX: tf.maxX, midY: tf.midY, height: tf.height))
        }
        footers.sort { $0.midY < $1.midY }

        return AXSnapshot(
            window: window.1,
            title: titleNode?.text,
            liveStatus: status?.frame,
            liveStatusText: status?.text,
            footers: footers
        )
    }

    /// Reads only the conversation popup in Chromium's title bar. Unlike `snapshot(pid:)`, this
    /// never descends into the transcript, so fixed-position mode can follow chat switches on its
    /// one-second tick without walking thousands of message nodes.
    static func conversationTitle(pid: pid_t) -> String? {
        if let cached = cachedConversationTitle, cached.pid == pid {
            if let title = popupText(cached.element) { return title }
            cachedConversationTitle = nil
        }
        let app = preparedApplication(pid: pid)
        let windows = elements(app, kAXWindowsAttribute)
        let candidates = windows.compactMap { element -> (AXUIElement, AXRect)? in
            guard let frame = frame(element), frame.width >= 640, frame.height >= 440 else { return nil }
            return (element, frame)
        }
        guard let (window, windowFrame) = candidates.max(by: { $0.1.area < $1.1.area }) else { return nil }

        var stack: [(AXUIElement, Int)] = [(window, 0)]
        var inspected = 0
        while let (element, depth) = stack.popLast(), inspected < 600 {
            inspected += 1
            let role = string(element, kAXRoleAttribute) ?? ""
            let elementFrame = frame(element)
            let children = elements(element, kAXChildrenAttribute)
            if role == "AXPopUpButton", let f = elementFrame,
               f.y >= windowFrame.y - 2, f.y <= windowFrame.y + 58,
               f.x >= windowFrame.x + 130, f.x <= windowFrame.x + 760,
               f.width >= 70, f.height >= 16 {
                if let text = popupText(element) {
                    cachedConversationTitle = (pid, element)
                    return text
                }
            }
            guard depth < 24 else { continue }
            for child in children.reversed() {
                // Containers may report no frame; keep those as possible paths. Any node with a
                // frame must touch the title-bar strip, which excludes the transcript entirely.
                if let f = frame(child), f.maxY < windowFrame.y - 4 || f.y > windowFrame.y + 64 { continue }
                stack.append((child, depth + 1))
            }
        }
        return nil
    }

    private static func popupText(_ element: AXUIElement) -> String? {
        let title = string(element, kAXTitleAttribute) ?? ""
        let value = string(element, kAXValueAttribute) ?? ""
        let description = string(element, kAXDescriptionAttribute) ?? ""
        var pieces: [String] = []
        for item in [title, value, description] where !item.isEmpty && !pieces.contains(item) { pieces.append(item) }
        let text = pieces.joined(separator: " | ").trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    private static func preparedApplication(pid: pid_t) -> AXUIElement {
        let app = AXUIElementCreateApplication(pid)
        if !preparedPIDs.contains(pid) {
            preparedPIDs.insert(pid)
            AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)
            AXUIElementSetAttributeValue(app, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue)
            usleep(160_000)
        }
        return app
    }

    private static func collect(_ element: AXUIElement, depth: Int, nodes: inout [Node], order: inout Int) {
        guard depth < 42, nodes.count < 7000 else { return }
        order += 1
        let role = string(element, kAXRoleAttribute) ?? ""
        if role == "AXStaticText" || role == "AXButton" || role == "AXPopUpButton" {
            let title = string(element, kAXTitleAttribute) ?? ""
            let value = string(element, kAXValueAttribute) ?? ""
            let description = string(element, kAXDescriptionAttribute) ?? ""
            var pieces: [String] = []
            for item in [title, value, description] where !item.isEmpty && !pieces.contains(item) { pieces.append(item) }
            let text = pieces.joined(separator: " | ").trimmingCharacters(in: .whitespacesAndNewlines)
            nodes.append(Node(role: role, text: text, frame: frame(element), order: order))
        }
        // Accessibility leaf roles have no useful descendants. Asking Chromium for children of
        // every text/button node in a long transcript is extremely expensive (and was the source
        // of a near-100%-CPU idle burn), so only descend through structural container roles.
        if ["AXStaticText", "AXButton", "AXPopUpButton", "AXImage", "AXLink", "AXTextField", "AXTextArea", "AXCheckBox", "AXRadioButton", "AXMenuItem", "AXMenuBarItem", "AXValueIndicator"].contains(role) {
            return
        }
        for child in elements(element, kAXChildrenAttribute) {
            collect(child, depth: depth + 1, nodes: &nodes, order: &order)
        }
    }

    private static func string(_ element: AXUIElement, _ attribute: String) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success, let value else { return nil }
        if let s = value as? String { return s }
        if let n = value as? NSNumber { return n.stringValue }
        return nil
    }

    private static func elements(_ element: AXUIElement, _ attribute: String) -> [AXUIElement] {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success, let value else { return [] }
        return value as? [AXUIElement] ?? []
    }

    private static func frame(_ element: AXUIElement) -> AXRect? {
        var pv: CFTypeRef?
        var sv: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXPositionAttribute as CFString, &pv) == .success,
              AXUIElementCopyAttributeValue(element, kAXSizeAttribute as CFString, &sv) == .success,
              let pv, let sv else { return nil }
        var p = CGPoint.zero
        var s = CGSize.zero
        guard AXValueGetValue(pv as! AXValue, .cgPoint, &p), AXValueGetValue(sv as! AXValue, .cgSize, &s),
              p.x.isFinite, p.y.isFinite, s.width.isFinite, s.height.isFinite,
              s.width > 0.5, s.height > 0.5 else { return nil }
        return AXRect(x: p.x, y: p.y, width: s.width, height: s.height)
    }
}
