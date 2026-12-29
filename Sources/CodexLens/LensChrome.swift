import AppKit
import SwiftUI

/// AppKit-side Liquid Glass chrome. macOS 26 and later get the system glass material;
/// earlier supported systems fall back to vibrancy without changing layout or behavior.
enum LensChrome {
    static func makeSettingsBackdrop<Content: View>(hosting: NSHostingView<Content>) -> NSView {
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView()
            glass.style = .regular
            glass.cornerRadius = 28
            glass.tintColor = NSColor(srgbRed: 0.055, green: 0.12, blue: 0.105, alpha: 0.40)
            glass.contentView = hosting
            pin(hosting, to: glass)
            return glass
        }

        let fallback = NSVisualEffectView()
        fallback.material = .hudWindow
        fallback.blendingMode = .behindWindow
        fallback.state = .active
        fallback.wantsLayer = true
        fallback.layer?.cornerRadius = 28
        fallback.layer?.masksToBounds = true
        fallback.addSubview(hosting)
        pin(hosting, to: fallback)
        return fallback
    }

    static func makeOverlayBackdrop(glassLabel: NSTextField, plainLabel: NSTextField) -> LensOverlayChromeView {
        LensOverlayChromeView(glassLabel: glassLabel, plainLabel: plainLabel)
    }

    static func updateSettingsGlass(_ backdrop: NSView, transparency: Double) {
        let t = min(max(transparency, 0), 1)
        if #available(macOS 26.0, *), let glass = backdrop as? NSGlassEffectView {
            glass.tintColor = NSColor(
                srgbRed: 0.055,
                green: 0.12,
                blue: 0.105,
                alpha: 0.04 + 0.55 * (1 - t)
            )
        } else if let fallback = backdrop as? NSVisualEffectView {
            fallback.layer?.backgroundColor = NSColor(
                srgbRed: 0.055,
                green: 0.12,
                blue: 0.105,
                alpha: 0.10 + 0.30 * (1 - t)
            ).cgColor
        }
    }

    private static func pin(_ child: NSView, to parent: NSView) {
        child.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            child.leadingAnchor.constraint(equalTo: parent.leadingAnchor),
            child.trailingAnchor.constraint(equalTo: parent.trailingAnchor),
            child.topAnchor.constraint(equalTo: parent.topAnchor),
            child.bottomAnchor.constraint(equalTo: parent.bottomAnchor),
        ])
    }
}

/// Switches between a refractive glass capsule and bare, shadowed text without recreating panels.
final class LensOverlayChromeView: NSView {
    private let glassBackdrop: NSView
    private let plainLabel: NSTextField
    private var showsBackdrop = true

    init(glassLabel: NSTextField, plainLabel: NSTextField) {
        self.plainLabel = plainLabel
        self.glassBackdrop = Self.makeGlassBackdrop(label: glassLabel)
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor

        addSubview(glassBackdrop)
        Self.pin(glassBackdrop, to: self)

        plainLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(plainLabel)
        NSLayoutConstraint.activate([
            plainLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            plainLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        plainLabel.isHidden = true
    }

    required init?(coder: NSCoder) { nil }

    func setShowsBackdrop(_ show: Bool) {
        guard showsBackdrop != show else { return }
        showsBackdrop = show
        glassBackdrop.isHidden = !show
        plainLabel.isHidden = show
    }

    func setGlassTransparency(_ transparency: Double) {
        let t = min(max(transparency, 0), 1)
        if #available(macOS 26.0, *), let glass = glassBackdrop as? NSGlassEffectView {
            glass.tintColor = NSColor(
                srgbRed: 0.10,
                green: 0.27,
                blue: 0.24,
                alpha: 0.03 + 0.30 * (1 - t)
            )
        }
        if let finish = glassBackdrop.subviews.first(where: { $0 is OverlayGlassFinishView }) as? OverlayGlassFinishView {
            finish.strength = CGFloat(0.20 + 0.80 * (1 - t))
            finish.needsDisplay = true
        }
    }

    private static func makeGlassBackdrop(label: NSTextField) -> NSView {
        let finish = OverlayGlassFinishView()
        finish.addSubview(label)
        label.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: finish.centerXAnchor),
            label.centerYAnchor.constraint(equalTo: finish.centerYAnchor),
        ])

        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView()
            // Clear glass keeps the title bar visible through the capsule instead of painting an
            // opaque grey oval. The finish view contributes the specular rim and cool reflection.
            glass.style = .clear
            glass.cornerRadius = 11
            glass.tintColor = NSColor(srgbRed: 0.10, green: 0.27, blue: 0.24, alpha: 0.20)
            glass.contentView = finish
            pin(finish, to: glass)
            return glass
        }

        let fallback = NSVisualEffectView()
        fallback.material = .hudWindow
        fallback.blendingMode = .behindWindow
        fallback.state = .active
        fallback.wantsLayer = true
        fallback.layer?.cornerRadius = 11
        fallback.layer?.masksToBounds = true
        fallback.addSubview(finish)
        pin(finish, to: fallback)
        return fallback
    }

    private static func pin(_ child: NSView, to parent: NSView) {
        child.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            child.leadingAnchor.constraint(equalTo: parent.leadingAnchor),
            child.trailingAnchor.constraint(equalTo: parent.trailingAnchor),
            child.topAnchor.constraint(equalTo: parent.topAnchor),
            child.bottomAnchor.constraint(equalTo: parent.bottomAnchor),
        ])
    }
}

private final class OverlayGlassFinishView: NSView {
    var strength: CGFloat = 0.72

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.saveGState()
        let body = NSBezierPath(roundedRect: bounds, xRadius: bounds.height / 2, yRadius: bounds.height / 2)
        body.addClip()

        let gloss = NSGradient(colorsAndLocations:
            (NSColor.white.withAlphaComponent(0.24 * strength), 0.0),
            (NSColor.white.withAlphaComponent(0.055 * strength), 0.42),
            (NSColor.clear, 0.62),
            (NSColor(srgbRed: 0.48, green: 0.78, blue: 1.0, alpha: 0.07 * strength), 1.0)
        )
        gloss?.draw(in: bounds, angle: -90)

        let rim = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.65, dy: 0.65), xRadius: bounds.height / 2 - 0.65, yRadius: bounds.height / 2 - 0.65)
        rim.lineWidth = 1.1
        NSGradient(
            starting: NSColor.white.withAlphaComponent(0.62 * strength),
            ending: NSColor.white.withAlphaComponent(0.08 * strength)
        )?.draw(in: rim, angle: -90)

        // A single restrained specular glint near the leading edge makes the capsule read as glass.
        let glint = NSBezierPath(roundedRect: NSRect(x: 10, y: bounds.height - 6, width: min(30, bounds.width * 0.24), height: 2), xRadius: 1, yRadius: 1)
        NSColor.white.withAlphaComponent(0.26 * strength).setFill()
        glint.fill()
        context.restoreGState()
    }
}

private struct LensGlassSurfaceModifier: ViewModifier {
    let cornerRadius: CGFloat
    let tint: Color
    let interactive: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if #available(macOS 26.0, *) {
            content.glassEffect(
                .regular.tint(tint).interactive(interactive),
                in: shape
            )
        } else {
            content
                .background(.ultraThinMaterial, in: shape)
                .background(tint, in: shape)
                .overlay {
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.22), .white.opacity(0.045)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.8
                    )
                }
        }
    }
}

extension View {
    func lensGlassSurface(
        cornerRadius: CGFloat,
        tint: Color = .clear,
        interactive: Bool = false
    ) -> some View {
        modifier(LensGlassSurfaceModifier(cornerRadius: cornerRadius, tint: tint, interactive: interactive))
    }

    @ViewBuilder
    func lensGlassButton(prominent: Bool = false) -> some View {
        if #available(macOS 26.0, *) {
            if prominent {
                buttonStyle(.glassProminent).tint(Color(red: 0.34, green: 0.78, blue: 0.62))
            } else {
                buttonStyle(.glass)
            }
        } else if prominent {
            buttonStyle(.borderedProminent).tint(Color(red: 0.34, green: 0.78, blue: 0.62))
        } else {
            buttonStyle(.bordered)
        }
    }
}
