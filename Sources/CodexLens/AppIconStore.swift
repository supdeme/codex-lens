import AppKit
import UniformTypeIdentifiers

enum AppIconStoreError: LocalizedError {
    case unreadableImage

    var errorDescription: String? {
        switch self {
        case .unreadableImage: return "无法读取所选图片，请换一张 PNG、JPG 或 HEIC 图片"
        }
    }
}

enum AppIconStore {
    private static let iconDirectory = "Codex Lens"
    private static let customFileName = "custom-icon.png"

    static var customIconURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support", isDirectory: true)
            .appendingPathComponent(iconDirectory, isDirectory: true)
            .appendingPathComponent(customFileName)
    }

    static var hasCustomIcon: Bool {
        FileManager.default.fileExists(atPath: customIconURL.path)
    }

    static func iconForDisplay() -> NSImage {
        if let custom = NSImage(contentsOf: customIconURL) { return custom }
        if let url = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let builtIn = NSImage(contentsOf: url) { return builtIn }
        return NSApp.applicationIconImage
    }

    static func applySavedIcon() {
        if let custom = NSImage(contentsOf: customIconURL) {
            NSApp.applicationIconImage = custom
        }
        // With no custom file, keep macOS's lazily loaded bundle icon untouched. Decoding the
        // 1024 px .icns ourselves here added several MB to every normal cold launch.
    }

    static func pickAndInstall() throws -> Bool {
        let panel = NSOpenPanel()
        panel.title = "选择 Codex Lens 图标"
        panel.prompt = "使用这张图片"
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.message = "图片会居中裁成圆角图标，仅保存在这台 Mac 上"
        guard panel.runModal() == .OK, let url = panel.url else { return false }
        try install(from: url)
        return true
    }

    static func install(from sourceURL: URL) throws {
        guard let data = try? Data(contentsOf: sourceURL), let image = NSImage(data: data),
              let normalized = normalizedPNG(from: image) else {
            throw AppIconStoreError.unreadableImage
        }
        let directory = customIconURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try normalized.write(to: customIconURL, options: .atomic)
        if let custom = NSImage(data: normalized) { NSApp.applicationIconImage = custom }
    }

    static func reset() {
        try? FileManager.default.removeItem(at: customIconURL)
        if let url = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let builtIn = NSImage(contentsOf: url) {
            NSApp.applicationIconImage = builtIn
        }
    }

    /// Center-crops an arbitrary image into a 1024 px transparent rounded macOS-style tile.
    static func normalizedPNG(from image: NSImage) -> Data? {
        let side = 1024
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: side,
            pixelsHigh: side,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else { return nil }
        rep.size = NSSize(width: side, height: side)
        guard let context = NSGraphicsContext(bitmapImageRep: rep) else { return nil }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        context.imageInterpolation = .high
        NSColor.clear.setFill()
        NSRect(x: 0, y: 0, width: side, height: side).fill()

        let tile = NSRect(x: 72, y: 72, width: 880, height: 880)
        let clip = NSBezierPath(roundedRect: tile, xRadius: 215, yRadius: 215)
        clip.addClip()

        let source = image.size
        guard source.width > 0, source.height > 0 else {
            NSGraphicsContext.restoreGraphicsState()
            return nil
        }
        let scale = max(tile.width / source.width, tile.height / source.height)
        let drawSize = NSSize(width: source.width * scale, height: source.height * scale)
        let drawRect = NSRect(
            x: tile.midX - drawSize.width / 2,
            y: tile.midY - drawSize.height / 2,
            width: drawSize.width,
            height: drawSize.height
        )
        image.draw(in: drawRect, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        NSGraphicsContext.restoreGraphicsState()
        return rep.representation(using: .png, properties: [:])
    }
}
