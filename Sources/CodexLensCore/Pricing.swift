import Foundation

struct ModelPrice {
    let cachedInput: Double
    let missedInput: Double
    let output: Double
}

public enum DeepSeekPricing {
    // CNY per million tokens, [off-peak, peak]. Mirrors the public DeepSeek V4.1 table.
    private static let flash = (ModelPrice(cachedInput: 0.02, missedInput: 1.0, output: 4.0),
                                ModelPrice(cachedInput: 0.04, missedInput: 2.0, output: 8.0))
    private static let pro = (ModelPrice(cachedInput: 0.15, missedInput: 4.5, output: 13.5),
                              ModelPrice(cachedInput: 0.30, missedInput: 9.0, output: 27.0))

    private static var beijing: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        return c
    }

    public static func isPeak(_ date: Date) -> Bool {
        let parts = beijing.dateComponents([.weekday, .hour, .minute, .second], from: date)
        guard let weekday = parts.weekday, let hour = parts.hour else { return false }
        guard (2...6).contains(weekday) else { return false }
        if hour == 12 || hour == 18 { return false }
        if parts.minute != 0 || parts.second != 0 {
            // Half-open windows remain easy to reason about: [09:00, 12:00), [14:00, 18:00).
        }
        return (hour >= 9 && hour < 12) || (hour >= 14 && hour < 18)
    }

    static func price(model: String, date: Date) -> ModelPrice {
        let m = model.lowercased()
        let table = (m.contains("pro") || m.contains("reasoner") || m.contains("r1")) ? pro : flash
        return isPeak(date) ? table.1 : table.0
    }

    public static func cost(usage: TokenUsage, model: String, at date: Date) -> Double {
        let p = price(model: model, date: date)
        // Codex reports cached_input_tokens as a subset of input_tokens. Reasoning is already in output.
        let cached = min(max(0, usage.cachedInput), max(0, usage.input))
        let missed = max(0, usage.input - cached)
        let output = max(0, usage.output)
        return Double(cached) / 1_000_000 * p.cachedInput
            + Double(missed) / 1_000_000 * p.missedInput
            + Double(output) / 1_000_000 * p.output
    }
}
