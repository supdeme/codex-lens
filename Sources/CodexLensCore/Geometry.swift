import Foundation

/// Top-left-origin rectangle shared by the accessibility bridge and the notification card.
public struct AXRect: Equatable {
    public let x: CGFloat
    public let y: CGFloat
    public let width: CGFloat
    public let height: CGFloat

    public init(x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public var maxX: CGFloat { x + width }
    public var maxY: CGFloat { y + height }
    public var midY: CGFloat { y + height / 2 }
    public var area: CGFloat { width * height }
}
