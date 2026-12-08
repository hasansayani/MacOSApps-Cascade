import Foundation

/// Tokens of the Lagoon Glass design language: an aqua ground, a tropical-teal accent, glass panels
/// with 16 pt corners, and eight vivid colors for telling things apart.
public enum Lagoon {
    /// One mode (light or dark) of the language.
    public struct Mode: Equatable, Sendable {
        public let ground: RGBColor
        /// Glass fill: white at this opacity.
        public let glassOpacity: Double
        /// Glass edge: white at this opacity.
        public let edgeOpacity: Double
        public let text: RGBColor
        public let secondary: RGBColor
        public let accent: RGBColor
        /// Text and symbols placed on the accent.
        public let onAccent: RGBColor
        /// Accent for text and thin lines on the ground, darker than `accent` in light mode for contrast.
        public let ink: RGBColor
        /// The eight distinguishing colors.
        public let palette: [RGBColor]
    }

    public static let cornerRadius: Double = 16
    public static let blurRadius: Double = 18

    public static let light = Mode(
        ground: hex(0xDFF5F0), glassOpacity: 0.55, edgeOpacity: 0.8,
        text: hex(0x062421), secondary: hex(0x2F5652), accent: hex(0x0FBF9F), onAccent: hex(0x032722),
        ink: hex(0x00735F),
        palette: [0xFF3B5C, 0x4F46E5, 0x65B30F, 0xEC4899, 0xFFB000, 0xA855F7, 0x1E9BF0, 0xFF6A13].map(hex))

    public static let dark = Mode(
        ground: hex(0x04191A), glassOpacity: 0.08, edgeOpacity: 0.16,
        text: hex(0xE8FBF7), secondary: hex(0x93C2BB), accent: hex(0x2EE6C4), onAccent: hex(0x02231D),
        ink: hex(0x2EE6C4),
        palette: [0xFF6B84, 0x8B85FF, 0x9BE04A, 0xFF6BBE, 0xFFC53D, 0xC69BFF, 0x5CC2FF, 0xFF8F4D].map(hex))

    public static func mode(dark isDark: Bool) -> Mode { isDark ? dark : light }

    /// Gives each app one of the palette's colors, distinct while there are enough colors: the entry
    /// whose hue is nearest the app's icon color. Apps keep the entry they had while it stays free, so
    /// colors don't shuffle as other apps open and close.
    ///
    /// - Parameters:
    ///   - apps: app keys in priority order, each with its icon's hues (0..<1), most dominant first.
    ///   - previous: app key → palette index from last time.
    /// - Returns: app key → index into `palette`.
    public static func assignColors(apps: [(key: String, candidates: [Double])], previous: [String: Int] = [:],
                                    paletteCount: Int = Lagoon.light.palette.count) -> [String: Int] {
        guard paletteCount > 0 else { return [:] }
        let hues = light.palette.prefix(paletteCount).map(hue)
        var assigned: [String: Int] = [:]
        var used = Set<Int>()

        for app in apps {
            if let index = previous[app.key], index >= 0, index < paletteCount, !used.contains(index) {
                assigned[app.key] = index
                used.insert(index)
            }
        }
        for app in apps where assigned[app.key] == nil {
            // All colors taken: start reusing, still nearest the icon.
            if used.count == paletteCount { used.removeAll() }
            let preferred = app.candidates.first ?? BorderPalette.stableHue(for: app.key)
            let free = (0..<paletteCount).filter { !used.contains($0) }
            let index = free.min {
                let a = BorderPalette.hueDistance(hues[$0], preferred), b = BorderPalette.hueDistance(hues[$1], preferred)
                return a != b ? a < b : $0 < $1
            }!
            assigned[app.key] = index
            used.insert(index)
        }
        return assigned
    }

    /// Hue of a color in 0..<1 (0 for grays).
    public static func hue(_ c: RGBColor) -> Double {
        let maxC = max(c.red, c.green, c.blue), minC = min(c.red, c.green, c.blue)
        let delta = maxC - minC
        guard delta > 0 else { return 0 }
        var h: Double
        if maxC == c.red {
            h = (c.green - c.blue) / delta
        } else if maxC == c.green {
            h = (c.blue - c.red) / delta + 2
        } else {
            h = (c.red - c.green) / delta + 4
        }
        h /= 6
        return h < 0 ? h + 1 : h
    }

    static func hex(_ value: Int) -> RGBColor {
        RGBColor(red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255,
                 blue: Double(value & 0xFF) / 255)
    }
}
