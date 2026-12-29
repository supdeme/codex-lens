import AppKit
import XCTest
@testable import CodexLens
@testable import CodexLensCore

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
        XCTAssertEqual(LensFormat.tokens(8_869_626, style: .chinese), "887万")
        XCTAssertEqual(LensFormat.tokens(402_000_000, style: .chinese), "4.02亿")
        XCTAssertEqual(LensFormat.tokens(12_436, style: .chinese), "1.24万")
        XCTAssertEqual(LensFormat.tokens(8_870_000, style: .full), "8,870,000")
        XCTAssertEqual(LensFormat.cost(0.0824, unit: .code), "CNY 0.0824")
        XCTAssertEqual(LensFormat.elapsed(65), "01:05")
        XCTAssertEqual(LensFormat.elapsed(3661), "1:01:01")
        XCTAssertEqual(LensFormat.duration(125_000, style: .chinese), "2分5秒")
        XCTAssertEqual(LensFormat.duration(125_000, style: .clock), "02:05")
    }

    func testCompletedTurnSummaryAlwaysIncludesPriceAndTokens() {
        XCTAssertEqual(
            LensFormat.completedTurn(cost: 0.0824, tokens: 12_436),
            "上一轮 ¥0.0824 · 12.4K tokens"
        )
    }

    func testThemePaletteRoundTripAndNeutralPreset() {
        let blue = ThemePalette(hex: "#66C7FF")
        XCTAssertEqual(blue.hex, "#66C7FF")
        XCTAssertFalse(blue.isNeutral)
        let clear = ThemePalette(hex: "#F2F5F5")
        XCTAssertEqual(clear.hex, "#F2F5F5")
        XCTAssertTrue(clear.isNeutral)
        XCTAssertEqual(ThemePalette(hex: "not-a-color").hex, ThemePalette.mint.hex)
    }

    func testOffsetInputAcceptsSignedNumbersRoundsAndClamps() {
        let range = -120.0...160.0
        XCTAssertEqual(OffsetInputParser.commit("42", current: 0, range: range), 42)
        XCTAssertEqual(OffsetInputParser.commit("+12", current: 0, range: range), 12)
        XCTAssertEqual(OffsetInputParser.commit("-120", current: 0, range: range), -120)
        XCTAssertEqual(OffsetInputParser.commit("999", current: 5, range: range), 160)
        XCTAssertEqual(OffsetInputParser.commit("-999", current: 5, range: range), -120)
        XCTAssertEqual(OffsetInputParser.commit("12.6", current: 0, range: range), 13)
        XCTAssertEqual(OffsetInputParser.commit("abc", current: 7, range: range), 7)
    }

    func testCustomIconNormalizationProducesA1024RoundedTransparentPNG() throws {
        let sourceRep = try XCTUnwrap(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: 32, pixelsHigh: 32,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ))
        for y in 0..<32 { for x in 0..<32 { sourceRep.setColor(NSColor(calibratedRed: 0.2, green: 0.5, blue: 0.9, alpha: 1), atX: x, y: y) } }
        let sourcePNG = try XCTUnwrap(sourceRep.representation(using: .png, properties: [:]))
        let source = try XCTUnwrap(NSImage(data: sourcePNG))
        let normalized = try XCTUnwrap(AppIconStore.normalizedPNG(from: source))
        let result = try XCTUnwrap(NSBitmapImageRep(data: normalized))
        XCTAssertEqual(result.pixelsWide, 1024)
        XCTAssertEqual(result.pixelsHigh, 1024)
        XCTAssertLessThan(try XCTUnwrap(result.colorAt(x: 2, y: 2)).alphaComponent, 0.05)
        XCTAssertGreaterThan(try XCTUnwrap(result.colorAt(x: 512, y: 512)).alphaComponent, 0.95)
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

    func testLargeMostlyIrrelevantHistoryScansLinearlyAndKeepsRelevantRecords() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("codex-lens-large-history-\(UUID().uuidString)", isDirectory: true)
        defer { try? fm.removeItem(at: root) }
        let day = root.appendingPathComponent("2026/12/29", isDirectory: true)
        try fm.createDirectory(at: day, withIntermediateDirectories: true)
        let file = day.appendingPathComponent("rollout-2026-12-29T09-00-00-large.jsonl")

        let filler = String(repeating: "x", count: 180)
        let irrelevant = "{\"type\":\"response_item\",\"payload\":{\"type\":\"message\",\"content\":\"\(filler)\"}}\n"
        let thread = "thread-large"
        let prefix = [
            "{\"type\":\"session_meta\",\"payload\":{\"id\":\"\(thread)\"}}",
            "{\"type\":\"event_msg\",\"payload\":{\"type\":\"task_started\",\"turn_id\":\"t1\",\"root_turn_id\":\"t1\",\"started_at\":1000}}",
        ].joined(separator: "\n") + "\n"
        let suffix = [
            "{\"timestamp\":\"2026-12-29T01:00:00.000Z\",\"type\":\"token_usage_record\",\"payload\":{\"root_turn_id\":\"t1\",\"model\":\"deepseek-flash\",\"usage\":{\"input_tokens\":1000,\"cached_input_tokens\":800,\"output_tokens\":100,\"total_tokens\":1100}}}",
            "{\"type\":\"event_msg\",\"payload\":{\"type\":\"task_complete\",\"turn_id\":\"t1\",\"root_turn_id\":\"t1\",\"started_at\":1000,\"completed_at\":1060,\"duration_ms\":60000}}",
        ].joined(separator: "\n") + "\n"
        let contents = prefix + String(repeating: irrelevant, count: 30_000) + suffix
        try contents.write(to: file, atomically: true, encoding: .utf8)

        let started = CFAbsoluteTimeGetCurrent()
        let monitor = SessionMonitor(root: root)
        let elapsed = CFAbsoluteTimeGetCurrent() - started

        let turn = try XCTUnwrap(monitor.threads[thread]?.completedTurns.first)
        XCTAssertEqual(turn.usage.total, 1100)
        XCTAssertEqual(turn.costCNY, 0.001232, accuracy: 1e-10)
        XCTAssertEqual(turn.durationMs, 60000)
        XCTAssertLessThan(elapsed, 1.0, "A multi-megabyte history must scan in well under a second on this Mac")
    }

    func testSessionMonitorWaitsForCompleteAppendedLine() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("codex-lens-partial-line-\(UUID().uuidString)", isDirectory: true)
        defer { try? fm.removeItem(at: root) }
        let day = root.appendingPathComponent("2026/12/29", isDirectory: true)
        try fm.createDirectory(at: day, withIntermediateDirectories: true)
        let file = day.appendingPathComponent("rollout-2026-12-29T09-00-00-partial.jsonl")
        let thread = "thread-partial"
        let header = "{\"type\":\"session_meta\",\"payload\":{\"id\":\"\(thread)\"}}\n{\"type\":\"event_msg\",\"payload\":{\"type\":\"task_started\",\"turn_id\":\"t1\",\"root_turn_id\":\"t1\",\"started_at\":1000}}\n"
        let usage = "{\"timestamp\":\"2026-12-29T01:00:00.000Z\",\"type\":\"token_usage_record\",\"payload\":{\"root_turn_id\":\"t1\",\"model\":\"deepseek-flash\",\"usage\":{\"input_tokens\":1000,\"cached_input_tokens\":800,\"output_tokens\":100,\"total_tokens\":1100}}}\n"
        let usageData = Data(usage.utf8)
        let split = usageData.count / 2
        var initial = Data(header.utf8)
        initial.append(usageData.prefix(split))
        try initial.write(to: file)

        let monitor = SessionMonitor(root: root)
        XCTAssertEqual(monitor.threads[thread]?.activeTurn?.usage.total, 0)
        XCTAssertNil(monitor.threads[thread]?.activeTurn?.completedAt)

        let handle = try FileHandle(forWritingTo: file)
        try handle.seekToEnd()
        try handle.write(contentsOf: usageData.suffix(from: split))
        try handle.close()
        monitor.refresh()

        let active = try XCTUnwrap(monitor.threads[thread]?.activeTurn)
        XCTAssertEqual(active.usage.total, 1100)
        XCTAssertFalse(active.completed)
    }

    func testExactConversationTitleSelectsItsOwnReceiptWhileTotalsStayGlobal() throws {
        let fm = FileManager.default
        let base = fm.temporaryDirectory.appendingPathComponent("codex-lens-conversations-\(UUID().uuidString)", isDirectory: true)
        let root = base.appendingPathComponent("sessions", isDirectory: true)
        let index = base.appendingPathComponent("session_index.jsonl", isDirectory: true)
        defer { try? fm.removeItem(at: base) }
        let day = root.appendingPathComponent("2026/12/29", isDirectory: true)
        try fm.createDirectory(at: day, withIntermediateDirectories: true)
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let stamp = formatter.string(from: Date())

        func lines(id: String, input: Int, duration: Int) -> String {
            [
                "{\"type\":\"session_meta\",\"payload\":{\"id\":\"\(id)\"}}",
                "{\"type\":\"event_msg\",\"payload\":{\"type\":\"task_started\",\"turn_id\":\"turn-\(id)\",\"root_turn_id\":\"turn-\(id)\",\"started_at\":1000}}",
                "{\"timestamp\":\"\(stamp)\",\"type\":\"token_usage_record\",\"payload\":{\"root_turn_id\":\"turn-\(id)\",\"model\":\"deepseek-flash\",\"usage\":{\"input_tokens\":\(input),\"cached_input_tokens\":0,\"output_tokens\":0,\"total_tokens\":\(input)}}}",
                "{\"type\":\"event_msg\",\"payload\":{\"type\":\"task_complete\",\"turn_id\":\"turn-\(id)\",\"root_turn_id\":\"turn-\(id)\",\"started_at\":1000,\"completed_at\":\(1000 + duration / 1000),\"duration_ms\":\(duration)}}",
            ].joined(separator: "\n") + "\n"
        }
        try lines(id: "alpha", input: 1_000, duration: 100_000).write(to: day.appendingPathComponent("rollout-alpha.jsonl"), atomically: true, encoding: .utf8)
        try lines(id: "beta", input: 2_000, duration: 240_000).write(to: day.appendingPathComponent("rollout-beta.jsonl"), atomically: true, encoding: .utf8)
        let titleIndex = [
            "{\"id\":\"alpha\",\"thread_name\":\"Alpha 对话\"}",
            "{\"id\":\"beta\",\"thread_name\":\"Beta 对话\"}",
        ].joined(separator: "\n") + "\n"
        try titleIndex.write(to: index, atomically: true, encoding: .utf8)

        let monitor = SessionMonitor(root: root, titleIndexURL: index)
        let alpha = try XCTUnwrap(monitor.thread(matchingAXTitle: "Alpha 对话 | 其他辅助文本"))
        let beta = try XCTUnwrap(monitor.thread(matchingAXTitle: "Beta 对话"))
        XCTAssertEqual(alpha.id, "alpha")
        XCTAssertEqual(alpha.completedTurns.last?.usage.total, 1_000)
        XCTAssertEqual(alpha.completedTurns.last?.durationMs, 100_000)
        XCTAssertEqual(beta.id, "beta")
        XCTAssertEqual(beta.completedTurns.last?.usage.total, 2_000)
        XCTAssertEqual(beta.completedTurns.last?.durationMs, 240_000)
        XCTAssertNil(monitor.thread(matchingAXTitle: "未索引的新对话"))
        XCTAssertEqual(monitor.totalsForToday().tokens, 3_000)
        let summaries = monitor.conversationSummaries()
        XCTAssertEqual(summaries.count, 2)
        XCTAssertEqual(summaries.first(where: { $0.id == "alpha" })?.tokens, 1_000)
        XCTAssertEqual(summaries.first(where: { $0.id == "alpha" })?.title, "Alpha 对话")
        XCTAssertEqual(summaries.first(where: { $0.id == "beta" })?.tokens, 2_000)
        XCTAssertEqual(summaries.reduce(0) { $0 + $1.tokens }, 3_000)
    }

    func testAppSettingsRoundTripsDisplayChoicesAndLeavesLegacyKeysUntouched() throws {
        let suite = "CodexLensTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(false, forKey: "overlaysEnabled")
        defaults.set(false, forKey: "overlayGlassBackgroundEnabled")
        defaults.set("chinese", forKey: "tokenUnit")
        defaults.set("code", forKey: "costUnit")
        defaults.set("clock", forKey: "durationStyle")
        defaults.set("#66C7FF", forKey: "themeHex")
        defaults.set(0.75, forKey: "glassTransparency")
        defaults.set("below", forKey: "timerPlacement")
        defaults.set(17.0, forKey: "timerOffsetX")
        defaults.set("legacy-placeholder", forKey: "barkURL")

        let settings = AppSettings(defaults: defaults)
        XCTAssertFalse(settings.overlaysEnabled)
        XCTAssertFalse(settings.overlayGlassBackgroundEnabled)
        XCTAssertEqual(settings.tokenUnit, .chinese)
        XCTAssertEqual(settings.costUnit, .code)
        XCTAssertEqual(settings.durationStyle, .clock)
        XCTAssertEqual(settings.themeHex, "#66C7FF")
        XCTAssertEqual(settings.glassTransparency, 0.75)
        XCTAssertEqual(settings.timerPlacement, "below")
        XCTAssertEqual(settings.timerOffsetX, 17)
        XCTAssertEqual(defaults.string(forKey: "barkURL"), "legacy-placeholder")

        settings.overlaysEnabled = true
        settings.overlayGlassBackgroundEnabled = true
        settings.tokenUnit = .full
        settings.durationStyle = .chinese
        settings.themeHex = "#B49CFF"
        settings.glassTransparency = 0.8
        settings.timerOffsetY = -4
        XCTAssertTrue(defaults.bool(forKey: "overlaysEnabled"))
        XCTAssertTrue(defaults.bool(forKey: "overlayGlassBackgroundEnabled"))
        XCTAssertEqual(defaults.string(forKey: "tokenUnit"), "full")
        XCTAssertEqual(defaults.string(forKey: "costUnit"), "code")
        XCTAssertEqual(defaults.string(forKey: "durationStyle"), "chinese")
        XCTAssertEqual(defaults.string(forKey: "themeHex"), "#B49CFF")
        XCTAssertEqual(defaults.double(forKey: "glassTransparency"), 0.8)
        XCTAssertEqual(defaults.double(forKey: "timerOffsetY"), -4)
        XCTAssertEqual(defaults.string(forKey: "barkURL"), "legacy-placeholder")
    }

}
