import Cocoa
import SwiftUI
import CascadeCore

/// The Lagoon Glass appearance: colors, glass helpers and availability.
///
/// Lagoon is built on Liquid Glass, so it needs both the macOS 26 SDK at build time (Xcode 26, Swift 6.2)
/// and macOS 26 at run time. Anywhere else the option is hidden and everything stays classic.
enum LagoonTheme {
    static let isSupported: Bool = {
        #if compiler(>=6.2)
        if #available(macOS 26, *) { return true }
        #endif
        return false
    }()

    /// Whether Lagoon is in effect for these settings on this Mac.
    static func isActive(_ settings: CascadeSettings) -> Bool {
        settings.appearance == .lagoon && isSupported
    }

    static var systemIsDark: Bool {
        NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
    }

    static func color(_ c: CascadeCore.RGBColor, alpha: CGFloat = 1) -> NSColor {
        NSColor(srgbRed: CGFloat(c.red), green: CGFloat(c.green), blue: CGFloat(c.blue), alpha: alpha)
    }

    /// A color that follows light and dark mode wherever it is drawn.
    private static func dynamic(_ pick: @escaping (Lagoon.Mode) -> NSColor) -> NSColor {
        NSColor(name: nil) { appearance in
            pick(Lagoon.mode(dark: appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua))
        }
    }

    static let ground = dynamic { LagoonTheme.color($0.ground) }
    static let accent = dynamic { LagoonTheme.color($0.accent) }
    static let ink = dynamic { LagoonTheme.color($0.ink) }
    static let text = dynamic { LagoonTheme.color($0.text) }
    static let onAccent = dynamic { LagoonTheme.color($0.onAccent) }
    static let glassFill = dynamic { NSColor(white: 1, alpha: CGFloat($0.glassOpacity)) }
    static let glassEdge = dynamic { NSColor(white: 1, alpha: CGFloat($0.edgeOpacity)) }
    /// Unselected track of switches and segmented controls: text color at 10% (white at 14% in dark mode).
    static let track = dynamic { mode in
        mode.ground == Lagoon.dark.ground ? NSColor(white: 1, alpha: 0.14) : LagoonTheme.color(mode.text, alpha: 0.10)
    }
    /// The accent at 35%, for tinted buttons and row highlights.
    static let accentSoft = dynamic { LagoonTheme.color($0.accent, alpha: 0.35) }

    /// One of the eight distinguishing colors, in the light or dark variant.
    static func palette(_ index: Int, dark: Bool) -> NSColor {
        let colors = Lagoon.mode(dark: dark).palette
        return color(colors[((index % colors.count) + colors.count) % colors.count])
    }

    /// Menu bar icon colors, back to front: blue, purple and teal windows, coral in the fourth slot.
    /// The light-mode colors are saturated enough to read on light and dark menu bars.
    static var menuBarAccents: [NSColor] {
        [palette(6, dark: false), palette(5, dark: false), LagoonTheme.color(Lagoon.light.accent), palette(0, dark: false)]
    }
}

extension Color {
    static let lagoonGround = Color(nsColor: LagoonTheme.ground)
    static let lagoonAccent = Color(nsColor: LagoonTheme.accent)
    static let lagoonAccentSoft = Color(nsColor: LagoonTheme.accentSoft)
    static let lagoonOnAccent = Color(nsColor: LagoonTheme.onAccent)
    static let lagoonInk = Color(nsColor: LagoonTheme.ink)
    static let lagoonText = Color(nsColor: LagoonTheme.text)
    static let lagoonTrack = Color(nsColor: LagoonTheme.track)
    static let lagoonGlassFill = Color(nsColor: LagoonTheme.glassFill)
}

extension View {
    /// Liquid Glass in a 16 pt rounded rectangle, lightly tinted with the lagoon accent, when `active`.
    /// Draws nothing extra where Liquid Glass is unavailable (Lagoon can't be on there).
    @ViewBuilder
    func lagoonGlass(_ active: Bool, cornerRadius: CGFloat = CGFloat(Lagoon.cornerRadius)) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26, *) {
            if active {
                self.glassEffect(.regular.tint(Color.lagoonAccent.opacity(0.12)),
                                 in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            } else {
                self
            }
        } else {
            self
        }
        #else
        self
        #endif
    }
}

#if compiler(>=6.2)
/// Snap targets as Liquid Glass panels: a clear panel per cascade group, the one under the pointer
/// tinted lagoon teal, each labelled with its group number.
@available(macOS 26, *)
final class LagoonTargetsView: NSView {
    private struct Panel {
        let glass: NSGlassEffectView
        let label: NSTextField
    }

    private var panels: [Panel] = []
    private var state: (origin: CGPoint, targets: [DropTarget], highlighted: Int?)?

    override var isFlipped: Bool { true }   // match AX top-left coordinates

    func update(origin: CGPoint, targets: [DropTarget], highlighted: Int?) {
        if let state, state.origin == origin, state.targets == targets, state.highlighted == highlighted { return }
        state = (origin, targets, highlighted)

        while panels.count < targets.count { panels.append(makePanel()) }
        while panels.count > targets.count { panels.removeLast().glass.removeFromSuperview() }

        for (panel, target) in zip(panels, targets) {
            let hot = target.index == highlighted
            panel.glass.frame = target.region.offsetBy(dx: -origin.x, dy: -origin.y).insetBy(dx: 6, dy: 6)
            panel.glass.tintColor = hot ? LagoonTheme.accent.withAlphaComponent(0.45) : nil
            panel.label.stringValue = "Group \(target.index + 1)"
            panel.label.font = .systemFont(ofSize: hot ? 24 : 16, weight: hot ? .bold : .semibold)
            panel.label.textColor = hot ? LagoonTheme.text : LagoonTheme.ink
        }
    }

    private func makePanel() -> Panel {
        let glass = NSGlassEffectView()
        glass.cornerRadius = CGFloat(Lagoon.cornerRadius)
        let content = NSView()
        let label = NSTextField(labelWithString: "")
        label.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: content.centerXAnchor),
            label.centerYAnchor.constraint(equalTo: content.centerYAnchor),
        ])
        glass.contentView = content
        addSubview(glass)
        return Panel(glass: glass, label: label)
    }
}
#endif
