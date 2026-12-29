import Foundation

public struct TokenUsage: Equatable {
    public var input: Int
    public var cachedInput: Int
    public var cacheWrite: Int
    public var output: Int
    public var reasoning: Int
    public var total: Int

    public init(
        input: Int = 0,
        cachedInput: Int = 0,
        cacheWrite: Int = 0,
        output: Int = 0,
        reasoning: Int = 0,
        total: Int = 0
    ) {
        self.input = input
        self.cachedInput = cachedInput
        self.cacheWrite = cacheWrite
        self.output = output
        self.reasoning = reasoning
        self.total = total
    }

    public static func + (lhs: TokenUsage, rhs: TokenUsage) -> TokenUsage {
        TokenUsage(
            input: lhs.input + rhs.input,
            cachedInput: lhs.cachedInput + rhs.cachedInput,
            cacheWrite: lhs.cacheWrite + rhs.cacheWrite,
            output: lhs.output + rhs.output,
            reasoning: lhs.reasoning + rhs.reasoning,
            total: lhs.total + rhs.total
        )
    }

    public static func += (lhs: inout TokenUsage, rhs: TokenUsage) { lhs = lhs + rhs }
}

public struct TurnRecord {
    public let id: String
    public var startedAt: Date?
    public var completedAt: Date?
    public var durationMs: Int?
    public var usage: TokenUsage
    public var model: String
    public var costCNY: Double
    public var completed: Bool
    public var lastAgentMessage: String

    public init(id: String) {
        self.id = id
        startedAt = nil
        completedAt = nil
        durationMs = nil
        usage = TokenUsage()
        model = "deepseek-flash"
        costCNY = 0
        completed = false
        lastAgentMessage = ""
    }
}

public struct CompletionNotice {
    public let threadID: String
    public let threadTitle: String
    public let turnID: String
    public let costCNY: Double
    public let tokens: Int
    public let durationMs: Int
    public let completedAt: Date

    public init(
        threadID: String,
        threadTitle: String,
        turnID: String,
        costCNY: Double,
        tokens: Int,
        durationMs: Int,
        completedAt: Date
    ) {
        self.threadID = threadID
        self.threadTitle = threadTitle
        self.turnID = turnID
        self.costCNY = costCNY
        self.tokens = tokens
        self.durationMs = durationMs
        self.completedAt = completedAt
    }
}

public struct MoneyTotals {
    public var costCNY: Double
    public var tokens: Int

    public init(costCNY: Double = 0, tokens: Int = 0) {
        self.costCNY = costCNY
        self.tokens = tokens
    }
}

public struct ConversationUsage: Identifiable, Equatable {
    public let id: String
    public let title: String
    public let costCNY: Double
    public let tokens: Int
    public let updatedAt: Date

    public init(id: String, title: String, costCNY: Double, tokens: Int, updatedAt: Date) {
        self.id = id
        self.title = title
        self.costCNY = costCNY
        self.tokens = tokens
        self.updatedAt = updatedAt
    }
}

public enum TokenUnitStyle: String, CaseIterable {
    case compact
    case chinese
    case full
}

public enum CostUnitStyle: String, CaseIterable {
    case symbol
    case code
}

public enum DurationDisplayStyle: String, CaseIterable {
    case chinese
    case clock
}

public enum LensFormat {
    private static let posix = Locale(identifier: "en_US_POSIX")
    private static let clockFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = posix
        formatter.timeZone = .autoupdatingCurrent
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    public static func cost(_ value: Double) -> String {
        cost(value, unit: .symbol)
    }

    public static func cost(_ value: Double, unit: CostUnitStyle) -> String {
        let decimals = abs(value) < 0.1 ? 4 : 2
        let amount = String(format: "%.*f", locale: posix, decimals, value)
        return unit == .code ? "CNY \(amount)" : "¥\(amount)"
    }

    public static func compactTokens(_ value: Int) -> String {
        tokens(value, style: .compact)
    }

    public static func tokens(_ value: Int, style: TokenUnitStyle) -> String {
        let count = max(0, value)
        if style == .full { return fullTokens(count) }
        if style == .chinese { return chineseTokens(count) }
        return compactLatinTokens(count)
    }

    private static func compactLatinTokens(_ value: Int) -> String {
        let n = Double(max(0, value))
        if n >= 1_000_000 {
            let m = n / 1_000_000
            return String(format: m >= 100 ? "%.0fM" : "%.2fM", locale: posix, m)
        }
        if n >= 100_000 {
            return String(format: "%.0fK", locale: posix, n / 1_000)
        }
        if n >= 1_000 {
            return String(format: "%.1fK", locale: posix, n / 1_000)
        }
        return "\(max(0, value))"
    }

    private static func chineseTokens(_ value: Int) -> String {
        let n = Double(max(0, value))
        if n >= 100_000_000 { return chineseScaled(n / 100_000_000, suffix: "亿") }
        if n >= 10_000 { return chineseScaled(n / 10_000, suffix: "万") }
        return fullTokens(value)
    }

    private static func chineseScaled(_ value: Double, suffix: String) -> String {
        let decimals: Int = value >= 100 ? 0 : (value >= 10 ? 1 : 2)
        var text = String(format: "%.*f", locale: posix, decimals, value)
        if decimals > 0 {
            while text.last == "0" { text.removeLast() }
            if text.last == "." { text.removeLast() }
        }
        return text + suffix
    }

    private static func fullTokens(_ value: Int) -> String {
        let digits = String(max(0, value))
        var result = ""
        for (offset, character) in digits.enumerated() {
            if offset > 0, (digits.count - offset) % 3 == 0 { result.append(",") }
            result.append(character)
        }
        return result
    }

    public static func elapsed(_ seconds: Int) -> String {
        let s = max(0, seconds)
        let hours = s / 3600
        let minutes = (s % 3600) / 60
        let secs = s % 60
        if hours > 0 { return String(format: "%d:%02d:%02d", hours, minutes, secs) }
        return String(format: "%02d:%02d", minutes, secs)
    }

    public static func completedTurn(cost: Double, tokens: Int) -> String {
        "上一轮 \(self.cost(cost)) · \(compactTokens(tokens)) tokens"
    }

    public static func durationCN(_ milliseconds: Int) -> String {
        duration(milliseconds, style: .chinese)
    }

    public static func duration(_ milliseconds: Int, style: DurationDisplayStyle) -> String {
        if style == .clock { return elapsed(max(0, Int((Double(milliseconds) / 1000).rounded()))) }
        let seconds = max(0, Int((Double(milliseconds) / 1000).rounded()))
        if seconds < 60 { return "\(seconds)秒" }
        let minutes = seconds / 60
        let rest = seconds % 60
        if minutes < 60 { return rest == 0 ? "\(minutes)分钟" : "\(minutes)分\(rest)秒" }
        let hours = minutes / 60
        let mins = minutes % 60
        return mins == 0 ? "\(hours)小时" : "\(hours)小时\(mins)分"
    }

    public static func clock(_ date: Date) -> String {
        clockFormatter.string(from: date)
    }
}
