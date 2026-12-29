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

    static func makeOverlayBackdrop(label: NSTextField) -> NSView {
        let holder = NSView()
        holder.wantsLayer = true
        holder.addSubview(label)
        label.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            // Center the label's intrinsic size instead of stretching it edge-to-edge. NSTextField
            // draws attributed glyphs from the label origin when no paragraph style is embedded;
            // stretching left-aligned the timer text because its pill is wider than the glyphs.
            label.centerXAnchor.constraint(equalTo: holder.centerXAnchor),
            // Do not pin the label's intrinsic 14 pt height to both vertical edges. That let
            // Auto Layout compress the 22 pt glass panel to 14 pt, leaving the capsule visually
            // thinner than the layout frame and clipping its Liquid Glass edge treatment.
            label.centerYAnchor.constraint(equalTo: holder.centerYAnchor),
        ])

        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView()
            glass.style = .regular
            glass.cornerRadius = 11
            glass.tintColor = NSColor(srgbRed: 0.035, green: 0.075, blue: 0.067, alpha: 0.68)
            glass.contentView = holder
            pin(holder, to: glass)
            return glass
        }

        let fallback = NSVisualEffectView()
        fallback.material = .hudWindow
        fallback.blendingMode = .behindWindow
        fallback.state = .active
        fallback.wantsLayer = true
        fallback.layer?.cornerRadius = 11
        fallback.layer?.masksToBounds = true
        fallback.layer?.borderWidth = 0.75
        fallback.layer?.borderColor = NSColor.white.withAlphaComponent(0.16).cgColor
        fallback.addSubview(holder)
        pin(holder, to: fallback)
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
