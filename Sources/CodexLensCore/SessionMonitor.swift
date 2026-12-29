import Foundation
import Darwin

public final class SessionMonitor {
    public struct ThreadState {
        public let id: String
        public var title: String
        var path: String
        var updatedAt: Date
        var turns: [String: TurnRecord] = [:]
        var turnOrder: [String] = []
        var seenCompleted: Set<String> = []
        var daily: [String: MoneyTotals] = [:]

        public var completedTurns: [TurnRecord] {
            turnOrder.compactMap { turns[$0] }.filter(\.completed).sorted {
                ($0.completedAt ?? .distantPast) < ($1.completedAt ?? .distantPast)
            }
        }

        public var activeTurn: TurnRecord? {
            turnOrder.compactMap { turns[$0] }.last(where: { !$0.completed })
        }

        public var totalUsage: MoneyTotals {
            turns.values.reduce(into: MoneyTotals()) { result, turn in
                result.costCNY += turn.costCNY
                result.tokens += turn.usage.total
            }
        }
    }

    private struct FileCursor {
        var path: String
        var offset: UInt64 = 0
        var pending = Data()
        var threadID: String?
    }

    private struct FileSignature: Equatable {
        let size: Int?
        let modifiedAt: Date?
    }

    public let root: URL
    private let titleIndexURL: URL
    private static let relevantLineMarkers: [[UInt8]] = [
        "\"session_meta\"",
        "\"token_usage_record\"",
        "\"task_started\"",
        "\"task_complete\"",
    ].map { Array($0.utf8) }
    private static let fractionalISO8601: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
    private static let wholeSecondISO8601: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()
    private static let posix = Locale(identifier: "en_US_POSIX")
    private var cursors: [String: FileCursor] = [:]
    public private(set) var threads: [String: ThreadState] = [:]
    private var titles: [String: String] = [:]
    private var titlesSignature: FileSignature?

    public var onCompletion: ((CompletionNotice) -> Void)?
    public var onChange: (() -> Void)?

    public init(root: URL? = nil, titleIndexURL: URL? = nil) {
        let home = FileManager.default.homeDirectoryForCurrentUser
        if let root {
            self.root = root
        } else {
            self.root = home.appendingPathComponent(".codex/sessions", isDirectory: true)
        }
        self.titleIndexURL = titleIndexURL ?? home.appendingPathComponent(".codex/session_index.jsonl")
        refreshTitles()
        autoreleasepool {
            scan(isInitial: true)
        }
    }

    public func refresh() {
        refreshTitles()
        scan(isInitial: false)
    }

    public func thread(matchingAXTitle raw: String?) -> ThreadState? {
        if let raw {
            let wanted = raw.split(separator: "|").first.map(String.init)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? raw
            if let exact = threads.values.filter({ $0.title == wanted }).max(by: { $0.updatedAt < $1.updatedAt }) {
                return exact
            }
            // A selected chat that cannot be mapped must never borrow another chat's receipt.
            // Returning the latest thread here made old, inactive chats keep showing the most
            // recently written conversation until new log activity arrived.
            return wanted.isEmpty ? threads.values.max(by: { $0.updatedAt < $1.updatedAt }) : nil
        }
        return threads.values.max(by: { $0.updatedAt < $1.updatedAt })
    }

    public func totalsForToday() -> MoneyTotals {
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

    public func conversationSummaries() -> [ConversationUsage] {
        threads.values.compactMap { thread in
            let total = thread.totalUsage
            guard total.costCNY > 0 || total.tokens > 0 else { return nil }
            return ConversationUsage(
                id: thread.id,
                title: thread.title,
                costCNY: total.costCNY,
                tokens: total.tokens,
                updatedAt: thread.updatedAt
            )
        }.sorted { $0.updatedAt > $1.updatedAt }
    }

    public static func dayKey(_ date: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .autoupdatingCurrent
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        guard let year = parts.year, let month = parts.month, let day = parts.day else { return "" }
        return String(format: "%04d-%02d-%02d", locale: posix, year, month, day)
    }

    private func refreshTitles() {
        let index = titleIndexURL
        let values = try? index.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
        let signature = FileSignature(size: values?.fileSize, modifiedAt: values?.contentModificationDate)
        guard signature != titlesSignature else { return }
        guard let data = try? Data(contentsOf: index), let text = String(data: data, encoding: .utf8) else { return }
        titlesSignature = signature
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
        let fd = path.withCString { Darwin.open($0, O_RDONLY | O_CLOEXEC) }
        guard fd >= 0 else { return false }
        defer { _ = Darwin.close(fd) }
        guard Darwin.lseek(fd, off_t(offset), SEEK_SET) >= 0 else { return false }

        // Reuse one fixed read buffer. Repeatedly asking Foundation for a fresh one-megabyte
        // Data left over a hundred megabytes parked in malloc's small-allocation caches after
        // the initial 100 MB history sweep, even though the parsed session state was tiny.
        let capacity = 1 << 20
        let buffer = UnsafeMutableRawPointer.allocate(byteCount: capacity, alignment: 1)
        defer { buffer.deallocate() }
        var readAny = false
        while true {
            let count = Darwin.read(fd, buffer, capacity)
            if count < 0 {
                if errno == EINTR { continue }
                break
            }
            if count == 0 { break }
            readAny = true
            let chunk = Data(bytesNoCopy: buffer, count: count, deallocator: .none)
            cursor.offset += UInt64(count)
            consumeFrames(chunk, notify: notify, cursor: &cursor)
        }
        return readAny
    }

    private func consumeFrames(_ appended: Data, notify: Bool, cursor: inout FileCursor) {
        // Most of a rollout is conversation/tool payload that this monitor never uses. Frame
        // lines with a moving start index and only JSON-decode the few event types we consume;
        // removing each prefix from the front of one large Data made startup quadratic.
        let buffered: Data
        if cursor.pending.isEmpty {
            buffered = appended
        } else {
            cursor.pending.append(appended)
            buffered = cursor.pending
            cursor.pending = Data()
        }
        var lineStart = buffered.startIndex
        while lineStart < buffered.endIndex,
              let newline = buffered[lineStart...].firstIndex(of: 0x0A) {
            let line = buffered[lineStart..<newline]
            if Self.isRelevant(line) {
                let data = Data(line)
                autoreleasepool {
                    process(line: data, cursor: &cursor, notify: notify)
                }
            }
            lineStart = buffered.index(after: newline)
        }
        if lineStart < buffered.endIndex {
            cursor.pending = Data(buffered[lineStart...])
        }
    }

    private static func isRelevant(_ line: Data.SubSequence) -> Bool {
        guard !line.isEmpty else { return false }
        return line.withUnsafeBytes { bytes in
            guard let base = bytes.baseAddress else { return false }
            for marker in relevantLineMarkers {
                let found = marker.withUnsafeBytes { needle in
                    memmem(base, bytes.count, needle.baseAddress, needle.count) != nil
                }
                if found { return true }
            }
            return false
        }
    }

    private func process(line: Data, cursor: inout FileCursor, notify: Bool) {
        guard let obj = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
              let type = obj["type"] as? String,
              let payload = obj["payload"] as? [String: Any] else { return }
        let now = Date()

        if type == "session_meta" {
            guard let rawID = (payload["id"] as? String) ?? (payload["session_id"] as? String) else { return }
            let id = Self.owned(rawID)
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
            guard let rawTurnID = (payload["root_turn_id"] as? String) ?? (payload["turn_id"] as? String) else { return }
            let turnID = Self.owned(rawTurnID)
            let timestamp = Self.isoDate(obj["timestamp"] as? String) ?? now
            let model = Self.owned((payload["model"] as? String) ?? "deepseek-flash")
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
            guard let rawTurnID = (payload["root_turn_id"] as? String) ?? (payload["turn_id"] as? String) else { return }
            let turnID = Self.owned(rawTurnID)
            let seconds = (payload["started_at"] as? NSNumber)?.doubleValue
            var turn = state.turns[turnID] ?? TurnRecord(id: turnID)
            turn.startedAt = seconds.map { Date(timeIntervalSince1970: $0) } ?? turn.startedAt
            state.turns[turnID] = turn
            if !state.turnOrder.contains(turnID) { state.turnOrder.append(turnID) }
        } else if event == "task_complete" {
            guard let rawTurnID = (payload["root_turn_id"] as? String) ?? (payload["turn_id"] as? String) else { return }
            let turnID = Self.owned(rawTurnID)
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
            if let message = payload["last_agent_message"] as? String {
                turn.lastAgentMessage = Self.owned(message)
            }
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

    /// JSONSerialization can back bridged strings with the input chunk. The monitor retains turn
    /// IDs, model names and the last message across refreshes, so force a small owned copy and
    /// let the one-megabyte read buffer be released as soon as that chunk has been framed.
    private static func owned(_ value: String) -> String {
        String(decoding: Array(value.utf8), as: UTF8.self)
    }

    private static func isoDate(_ raw: String?) -> Date? {
        guard let raw else { return nil }
        return fractionalISO8601.date(from: raw) ?? wholeSecondISO8601.date(from: raw)
    }
}
