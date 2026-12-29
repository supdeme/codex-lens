import Foundation

struct TokenUsage: Equatable {
    var input = 0
    var cachedInput = 0
    var cacheWrite = 0
    var output = 0
    var reasoning = 0
    var total = 0

    static func + (lhs: TokenUsage, rhs: TokenUsage) -> TokenUsage {
        TokenUsage(
            input: lhs.input + rhs.input,
            cachedInput: lhs.cachedInput + rhs.cachedInput,
            cacheWrite: lhs.cacheWrite + rhs.cacheWrite,
            output: lhs.output + rhs.output,
            reasoning: lhs.reasoning + rhs.reasoning,
            total: lhs.total + rhs.total
        )
    }

    static func += (lhs: inout TokenUsage, rhs: TokenUsage) { lhs = lhs + rhs }
}

struct TurnRecord {
    let id: String
    var startedAt: Date?
    var completedAt: Date?
    var durationMs: Int?
    var usage = TokenUsage()
    var model = "deepseek-flash"
    var costCNY = 0.0
    var completed = false
    var lastAgentMessage = ""
}

struct CompletionNotice {
    let threadID: String
    let threadTitle: String
    let turnID: String
    let costCNY: Double
    let tokens: Int
    let durationMs: Int
    let completedAt: Date
}

struct MoneyTotals {
    var costCNY = 0.0
    var tokens = 0
}

enum LensFormat {
    private static let posix = Locale(identifier: "en_US_POSIX")

    static func cost(_ value: Double) -> String {
        let decimals = abs(value) < 0.1 ? 4 : 2
        return "¥" + String(format: "%.*f", locale: posix, decimals, value)
    }

    static func compactTokens(_ value: Int) -> String {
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

    static func elapsed(_ seconds: Int) -> String {
        let s = max(0, seconds)
        let hours = s / 3600
        let minutes = (s % 3600) / 60
        let secs = s % 60
        if hours > 0 { return String(format: "%d:%02d:%02d", hours, minutes, secs) }
        return String(format: "%02d:%02d", minutes, secs)
    }

    static func completedTurn(cost: Double, tokens: Int) -> String {
        "上一轮 \(self.cost(cost)) · \(compactTokens(tokens)) tokens"
    }

    static func durationCN(_ milliseconds: Int) -> String {
        let seconds = max(0, Int((Double(milliseconds) / 1000).rounded()))
        if seconds < 60 { return "\(seconds)秒" }
        let minutes = seconds / 60
        let rest = seconds % 60
        if minutes < 60 { return rest == 0 ? "\(minutes)分钟" : "\(minutes)分\(rest)秒" }
        let hours = minutes / 60
        let mins = minutes % 60
        return mins == 0 ? "\(hours)小时" : "\(hours)小时\(mins)分"
    }

    static func clock(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = posix
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }
}
