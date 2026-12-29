import Foundation

enum OffsetInputParser {
    static func commit(_ draft: String, current: Double, range: ClosedRange<Double>) -> Double {
        let cleaned = draft
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "+", with: "")
        guard let entered = Double(cleaned), entered.isFinite else { return current }
        return min(max(entered.rounded(), range.lowerBound), range.upperBound)
    }
}
