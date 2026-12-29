import XCTest
@testable import CodexLens

final class CoreTests: XCTestCase {
    func testPeakWindowsAreBeijingWeekdayHalfOpen() throws {
        func date(_ iso: String) -> Date {
            let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime]; return f.date(from: iso)!
        }
        XCTAssertTrue(DeepSeekPricing.isPeak(date("2026-12-29T01:00:00Z")))   // 09:00 Tuesday
        XCTAssertTrue(DeepSeekPricing.isPeak(date("2026-12-29T03:59:59Z")))   // 11:59:59
        XCTAssertFalse(DeepSeekPricing.isPeak(date("2026-12-29T04:00:00Z")))  // 12:00
        XCTAssertTrue(DeepSeekPricing.isPeak(date("2026-12-29T06:00:00Z")))   // 14:00
        XCTAssertFalse(DeepSeekPricing.isPeak(date("2026-12-29T10:00:00Z")))  // 18:00
        XCTAssertFalse(DeepSeekPricing.isPeak(date("2026-12-27T02:00:00Z")))  // Sunday
    }

    func testCachedTokensArePricedAsSubsetOfInput() {
        let usage = TokenUsage(input: 1000, cachedInput: 800, cacheWrite: 0, output: 100, reasoning: 40, total: 1100)
        let at = ISO8601DateFormatter().date(from: "2026-12-29T01:00:00Z")!
        let cost = DeepSeekPricing.cost(usage: usage, model: "deepseek-flash", at: at)
        XCTAssertEqual(cost, 0.001232, accuracy: 1e-10)
    }

    func testCompactFormatting() {
        XCTAssertEqual(LensFormat.cost(0.0824), "¥0.0824")
        XCTAssertEqual(LensFormat.cost(1.234), "¥1.23")
        XCTAssertEqual(LensFormat.compactTokens(12_436), "12.4K")
        XCTAssertEqual(LensFormat.compactTokens(8_869_626), "8.87M")
        XCTAssertEqual(LensFormat.elapsed(65), "01:05")
        XCTAssertEqual(LensFormat.elapsed(3661), "1:01:01")
    }

    func testCompletedTurnSummaryAlwaysIncludesPriceAndTokens() {
        XCTAssertEqual(
            LensFormat.completedTurn(cost: 0.0824, tokens: 12_436),
            "上一轮 ¥0.0824 · 12.4K tokens"
        )
    }

    func testSessionMonitorReadsHistoryAndEmitsOnlyNewCompletions() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("codex-lens-tests-\(UUID().uuidString)", isDirectory: true)
        defer { try? fm.removeItem(at: root) }
        let day = root.appendingPathComponent("2026/12/29", isDirectory: true)
        try fm.createDirectory(at: day, withIntermediateDirectories: true)
        let file = day.appendingPathComponent("rollout-2026-12-29T09-00-00-test.jsonl")
        let thread = "thread-test"
        let lines: [String] = [
            "{\"type\":\"session_meta\",\"payload\":{\"id\":\"\(thread)\",\"timestamp\":\"2026-12-29T00:59:00Z\"}}",
            "{\"type\":\"event_msg\",\"payload\":{\"type\":\"task_started\",\"turn_id\":\"t1\",\"root_turn_id\":\"t1\",\"started_at\":1000}}",
            "{\"timestamp\":\"2026-12-29T01:00:00.000Z\",\"type\":\"token_usage_record\",\"payload\":{\"root_turn_id\":\"t1\",\"model\":\"deepseek-flash\",\"usage\":{\"input_tokens\":1000,\"cached_input_tokens\":800,\"output_tokens\":100,\"reasoning_output_tokens\":40,\"total_tokens\":1100}}}",
            "{\"type\":\"event_msg\",\"payload\":{\"type\":\"task_complete\",\"turn_id\":\"t1\",\"root_turn_id\":\"t1\",\"started_at\":1000,\"completed_at\":1060,\"duration_ms\":60000}}",
        ]
        try (lines.joined(separator: "\n") + "\n").write(to: file, atomically: true, encoding: .utf8)

        let monitor = SessionMonitor(root: root)
        let first = try XCTUnwrap(monitor.threads[thread])
        XCTAssertEqual(first.completedTurns.count, 1)
        XCTAssertEqual(first.completedTurns[0].usage.total, 1100)
        XCTAssertEqual(first.completedTurns[0].costCNY, 0.001232, accuracy: 1e-10)

        let expectation = expectation(description: "new completion callback")
        var emitted: CompletionNotice?
        monitor.onCompletion = { notice in emitted = notice; expectation.fulfill() }
        let append = [
            "{\"type\":\"event_msg\",\"payload\":{\"type\":\"task_started\",\"turn_id\":\"t2\",\"root_turn_id\":\"t2\",\"started_at\":2000}}",
            "{\"timestamp\":\"2026-12-29T16:00:00.000Z\",\"type\":\"token_usage_record\",\"payload\":{\"root_turn_id\":\"t2\",\"model\":\"deepseek-flash\",\"usage\":{\"input_tokens\":100,\"cached_input_tokens\":0,\"output_tokens\":10,\"total_tokens\":110}}}",
            "{\"type\":\"event_msg\",\"payload\":{\"type\":\"task_complete\",\"turn_id\":\"t2\",\"root_turn_id\":\"t2\",\"started_at\":2000,\"completed_at\":2030,\"duration_ms\":30000}}",
        ].joined(separator: "\n") + "\n"
        let handle = try FileHandle(forWritingTo: file); try handle.seekToEnd(); try handle.write(contentsOf: Data(append.utf8)); try handle.close()
        monitor.refresh()
        wait(for: [expectation], timeout: 2)
        XCTAssertEqual(emitted?.turnID, "t2")
        XCTAssertEqual(emitted?.tokens, 110)
        XCTAssertEqual(emitted?.costCNY ?? -1, 0.00014, accuracy: 1e-10)
        XCTAssertEqual(emitted?.durationMs, 30000)
    }

    func testBarkRequestAcceptsPastedURL() throws {
        let config = PhonePushConfiguration(provider: "bark", barkURL: "https://api.day.app/abc123/hello/world")
        let req = try RemoteNotifier.request(title: "Codex 回答已完成", body: "time · cost", configuration: config)
        XCTAssertEqual(req.url?.absoluteString, "https://api.day.app/push")
        XCTAssertEqual(req.httpMethod, "POST")
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(req.httpBody)) as? [String: Any])
        XCTAssertEqual(json["device_key"] as? String, "abc123")
        XCTAssertEqual(json["title"] as? String, "Codex 回答已完成")
        XCTAssertEqual(json["level"] as? String, "timeSensitive")
    }

    func testNtfyRequestUsesHeadersAndToken() throws {
        let config = PhonePushConfiguration(provider: "ntfy", ntfyURL: "https://ntfy.sh/my-topic", ntfyToken: "tk_test")
        let req = try RemoteNotifier.request(title: "Done", body: "Body", configuration: config)
        XCTAssertEqual(req.url?.absoluteString, "https://ntfy.sh/my-topic")
        XCTAssertEqual(req.value(forHTTPHeaderField: "Title"), "Done")
        XCTAssertEqual(req.value(forHTTPHeaderField: "Authorization"), "Bearer tk_test")
        XCTAssertEqual(String(data: try XCTUnwrap(req.httpBody), encoding: .utf8), "Body")
    }
}
