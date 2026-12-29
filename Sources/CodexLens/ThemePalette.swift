import AppKit
import SwiftUI

struct ThemePalette: Equatable {
    let red: Double
    let green: Double
    let blue: Double

    init(red: Double, green: Double, blue: Double) {
        self.red = min(max(red, 0), 1)
        self.green = min(max(green, 0), 1)
        self.blue = min(max(blue, 0), 1)
    }

    init(hex: String, fallback: ThemePalette? = nil) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet(charactersIn: "# ")).uppercased()
        guard cleaned.count == 6, let value = UInt32(cleaned, radix: 16) else {
            self = fallback ?? ThemePalette(red: 140.0 / 255, green: 240.0 / 255, blue: 194.0 / 255)
            return
        }
        self.init(
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }

    init(color: Color) {
        let converted = NSColor(color).usingColorSpace(.sRGB) ?? .systemGreen
        self.init(
            red: Double(converted.redComponent),
            green: Double(converted.greenComponent),
            blue: Double(converted.blueComponent)
        )
    }

    static let mint = ThemePalette(hex: "#8CF0C2")
    static let presets: [(name: String, palette: ThemePalette)] = [
        ("薄荷", .mint),
        ("海蓝", ThemePalette(hex: "#66C7FF")),
        ("紫罗兰", ThemePalette(hex: "#B49CFF")),
        ("珊瑚", ThemePalette(hex: "#FF9B7A")),
        ("柠檬", ThemePalette(hex: "#F4D35E")),
        ("樱粉", ThemePalette(hex: "#FF8FB8")),
        ("无色", ThemePalette(hex: "#F2F5F5")),
    ]

    var hex: String {
        String(
            format: "#%02X%02X%02X",
            Int((red * 255).rounded()),
            Int((green * 255).rounded()),
            Int((blue * 255).rounded())
        )
    }

    var color: Color { Color(red: red, green: green, blue: blue) }
    var nsColor: NSColor { NSColor(srgbRed: red, green: green, blue: blue, alpha: 1) }
    var isNeutral: Bool { max(red, max(green, blue)) - min(red, min(green, blue)) < 0.04 }

    /// A darker version for borders, shadows and the sliding selector body.
    var deepColor: Color {
        if isNeutral {
            let value = max(0.10, red * 0.56)
            return Color(red: value, green: value, blue: value)
        }
        return Color(
            red: max(0.04, red * 0.52),
            green: max(0.08, green * 0.64),
            blue: max(0.08, blue * 0.62)
        )
    }
}
