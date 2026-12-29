import Foundation

final class SessionMonitor {
    struct ThreadState {
        let id: String
        var title: String
        var path: String
        var updatedAt: Date
        var turns: [String: TurnRecord] = [:]
        var turnOrder: [String] = []
        var seenCompleted: Set<String> = []
        var daily: [String: MoneyTotals] = [:]

        var completedTurns: [TurnRecord] {
            turnOrder.compactMap { turns[$0] }.filter(\.completed).sorted {
                ($0.completedAt ?? .distantPast) < ($1.completedAt ?? .distantPast)
            }
        }

        var activeTurn: TurnRecord? {
            turnOrder.compactMap { turns[$0] }.last(where: { !$0.completed })
        }
    }

    private struct FileCursor {
        var path: String
        var offset: UInt64 = 0
        var pending = Data()
        var threadID: String?
    }

    let root: URL
    private var cursors: [String: FileCursor] = [:]
    private(set) var threads: [String: ThreadState] = [:]
    private var titles: [String: String] = [:]

    var onCompletion: ((CompletionNotice) -> Void)?
    var onChange: (() -> Void)?

    init(root: URL? = nil) {
        if let root {
            self.root = root
        } else {
            let home = FileManager.default.homeDirectoryForCurrentUser
            self.root = home.appendingPathComponent(".codex/sessions", isDirectory: true)
        }
        refreshTitles()
        scan(isInitial: true)
    }

    func refresh() {
        refreshTitles()
        scan(isInitial: false)
    }

    func thread(matchingAXTitle raw: String?) -> ThreadState? {
        if let raw {
            let wanted = raw.split(separator: "|").first.map(String.init)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? raw
            if let exact = threads.values.filter({ $0.title == wanted }).max(by: { $0.updatedAt < $1.updatedAt }) {
                return exact
            }
        }
        return threads.values.max(by: { $0.updatedAt < $1.updatedAt })
    }

    func totalsForToday() -> MoneyTotals {
        let key = Self.dayKey(Date())
        var result = MoneyTotals()
        for thread in threads.values {
            if let t = thread.daily[key] {
                result.costCNY += t.costCNY
                result.tokens += t.tokens
            }
        }
        return result
    }

    static func dayKey(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    private func refreshTitles() {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let index = home.appendingPathComponent(".codex/session_index.jsonl")
        guard let data = try? Data(contentsOf: index), let text = String(data: data, encoding: .utf8) else { return }
        var updated: [String: String] = [:]
        for line in text.split(separator: "\n") {
            guard let obj = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
                  let id = obj["id"] as? String, let name = obj["thread_name"] as? String else { continue }
            updated[id] = name.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        titles = updated
        for (id, title) in updated where threads[id] != nil { threads[id]?.title = title }
    }

    private func scan(isInitial: Bool) {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(
            at: root,
            includingPropertiesForKeys: [.isRegularFileKey, .contentModificationDateKey, .fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else { return }

        var changed = false
        for case let url as URL in enumerator {
            guard url.pathExtension == "jsonl", url.lastPathComponent.hasPrefix("rollout-") else { continue }
            let path = url.path
            let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
            let size = UInt64(values?.fileSize ?? 0)

            if var cursor = cursors[path] {
                guard size > cursor.offset else {
                    if size < cursor.offset {
                        // Logs are append-only in normal operation. A truncated file is treated as new.
                        cursors.removeValue(forKey: path)
                        changed = true
                    }
                    continue
                }
                if consume(path: path, from: cursor.offset, notify: !isInitial, cursor: &cursor) {
                    cursors[path] = cursor
                    changed = true
                }
            } else {
                var cursor = FileCursor(path: path)
                _ = consume(path: path, from: 0, notify: !isInitial, cursor: &cursor)
                cursors[path] = cursor
                if let id = cursor.threadID { threads[id]?.updatedAt = values?.contentModificationDate ?? Date() }
                changed = true
            }
        }
        if changed { onChange?() }
    }

    @discardableResult
    private func consume(path: String, from offset: UInt64, notify: Bool, cursor: inout FileCursor) -> Bool {
        guard let handle = FileHandle(forReadingAtPath: path) else { return false }
        defer { try? handle.close() }
        do {
            try handle.seek(toOffset: offset)
            guard let appended = try handle.readToEnd(), !appended.isEmpty else { return false }
            cursor.offset += UInt64(appended.count)
            cursor.pending.append(appended)
        } catch { return false }

        while let newline = cursor.pending.firstIndex(of: 0x0A) {
            let line = cursor.pending.prefix(upTo: newline)
            cursor.pending.removeSubrange(...newline)
            guard !line.isEmpty else { continue }
            process(line: Data(line), cursor: &cursor, notify: notify)
        }
        return true
    }

    private func process(line: Data, cursor: inout FileCursor, notify: Bool) {
        guard let obj = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
              let type = obj["type"] as? String,
              let payload = obj["payload"] as? [String: Any] else { return }
        let now = Date()

        if type == "session_meta" {
            let id = (payload["id"] as? String) ?? (payload["session_id"] as? String)
            guard let id else { return }
            cursor.threadID = id
            if threads[id] == nil {
                threads[id] = ThreadState(id: id, title: titles[id] ?? "未命名对话", path: cursor.path, updatedAt: now)
            }
            return
        }

        guard let id = cursor.threadID, var state = threads[id] else { return }
        defer {
            state.updatedAt = now
            threads[id] = state
        }

        if type == "token_usage_record" {
            guard let turnID = (payload["root_turn_id"] as? String) ?? (payload["turn_id"] as? String) else { return }
            let timestamp = Self.isoDate(obj["timestamp"] as? String) ?? now
            let model = (payload["model"] as? String) ?? "deepseek-flash"
            let usage = Self.usage(payload["usage"] as? [String: Any])
            guard usage.total > 0 else { return }
            var turn = state.turns[turnID] ?? TurnRecord(id: turnID)
            if turn.startedAt == nil { turn.startedAt = timestamp }
            turn.usage += usage
            turn.model = model
            let cost = DeepSeekPricing.cost(usage: usage, model: model, at: timestamp)
            turn.costCNY += cost
            state.turns[turnID] = turn
            if !state.turnOrder.contains(turnID) { state.turnOrder.append(turnID) }
            let key = Self.dayKey(timestamp)
            var total = state.daily[key] ?? MoneyTotals()
            total.costCNY += cost
            total.tokens += usage.total
            state.daily[key] = total
            return
        }

        guard type == "event_msg", let event = payload["type"] as? String else { return }
        if event == "task_started" {
            guard let turnID = (payload["root_turn_id"] as? String) ?? (payload["turn_id"] as? String) else { return }
            let seconds = (payload["started_at"] as? NSNumber)?.doubleValue
            var turn = state.turns[turnID] ?? TurnRecord(id: turnID)
            turn.startedAt = seconds.map { Date(timeIntervalSince1970: $0) } ?? turn.startedAt
            state.turns[turnID] = turn
            if !state.turnOrder.contains(turnID) { state.turnOrder.append(turnID) }
        } else if event == "task_complete" {
            guard let turnID = (payload["root_turn_id"] as? String) ?? (payload["turn_id"] as? String) else { return }
            var turn = state.turns[turnID] ?? TurnRecord(id: turnID)
            if let seconds = (payload["completed_at"] as? NSNumber)?.doubleValue {
                turn.completedAt = Date(timeIntervalSince1970: seconds)
            }
            if let seconds = (payload["started_at"] as? NSNumber)?.doubleValue, turn.startedAt == nil {
                turn.startedAt = Date(timeIntervalSince1970: seconds)
            }
            if let ms = (payload["duration_ms"] as? NSNumber)?.intValue {
                turn.durationMs = ms
            } else if let start = turn.startedAt, let end = turn.completedAt {
                turn.durationMs = Int(end.timeIntervalSince(start) * 1000)
            }
            turn.completed = true
            turn.lastAgentMessage = (payload["last_agent_message"] as? String) ?? turn.lastAgentMessage
            state.turns[turnID] = turn
            if !state.turnOrder.contains(turnID) { state.turnOrder.append(turnID) }
            let isNew = !state.seenCompleted.contains(turnID)
            state.seenCompleted.insert(turnID)
            if notify && isNew {
                let notice = CompletionNotice(
                    threadID: id,
                    threadTitle: titles[id] ?? state.title,
                    turnID: turnID,
                    costCNY: turn.costCNY,
                    tokens: turn.usage.total,
                    durationMs: turn.durationMs ?? 0,
                    completedAt: turn.completedAt ?? now
                )
                DispatchQueue.main.async { [weak self] in self?.onCompletion?(notice) }
            }
        }
    }

    private static func usage(_ raw: [String: Any]?) -> TokenUsage {
        guard let raw else { return TokenUsage() }
        func n(_ key: String) -> Int { (raw[key] as? NSNumber)?.intValue ?? 0 }
        let input = n("input_tokens")
        let output = n("output_tokens")
        let total = n("total_tokens")
        return TokenUsage(
            input: input,
            cachedInput: n("cached_input_tokens"),
            cacheWrite: n("cache_write_input_tokens"),
            output: output,
            reasoning: n("reasoning_output_tokens"),
            total: total > 0 ? total : input + output
        )
    }

    private static func isoDate(_ raw: String?) -> Date? {
        guard let raw else { return nil }
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f.date(from: raw) { return d }
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: raw)
    }
}
