import Foundation

/// How cascaded windows are sized.
public enum SizeMode: String, Codable, CaseIterable, Sendable {
    /// Windows grow to fill their group region, shrinking as more windows join the stack.
    case auto
    /// Windows use a fixed percentage of their group region.
    case custom
}

/// How windows are distributed across cascade groups.
public enum GroupingMode: String, Codable, CaseIterable, Sendable {
    /// Each application's windows stay together; apps are balanced across groups.
    case application
    /// Apps are pinned to groups by rules you set; unassigned apps are balanced automatically.
    case manual
}

/// Which display(s) a cascade arranges.
public enum DisplayMode: String, Codable, CaseIterable, Sendable {
    /// Cascade each display's windows on that display (default).
    case eachDisplay
    /// Gather every window onto the display under the pointer.
    case pointerScreen
}

/// Modifier held while dropping a dragged window to snap it into a cascade group.
public enum SnapModifier: String, Codable, CaseIterable, Sendable {
    case shift, control, option, command
}

/// The menu bar icon. Drawn designs and SF Symbols are template images that follow the menu bar's
/// light/dark appearance; `custom` uses an image file the user picked.
public enum MenuBarIconStyle: String, Codable, CaseIterable, Sendable {
    case cascade, outline, cards, groups, solid
    case symbolStack, symbolLayers, symbolWindows
    case custom
}

/// How the menu bar icon is colored. Colored icons are easier to spot among other menu bar icons.
public enum MenuBarIconColor: String, Codable, CaseIterable, Sendable {
    /// Each window in the icon in its own color (green, blue, orange).
    case multicolor
    /// Neon colors: lime, cyan, magenta, yellow.
    case bright
    /// Deep colors: forest, navy, maroon, plum, with a light edge so they read on dark menu bars.
    case dark
    /// Black outlines, white bodies and pure yellow/cyan/magenta title bars, with a white edge.
    case highContrast
    /// The colors of the chosen app icon theme.
    case appTheme
    /// Shades of one color the user picks (`menuBarIconCustomColor`).
    case custom
    /// Black or white, following the menu bar (classic template icon).
    case monochrome
}

/// The app's overall look. `lagoon` restyles Settings, the snap overlay, window borders, the menu bar
/// icon and the app icon in the Lagoon Glass design language. It needs macOS 26 (Liquid Glass); on
/// older systems the option is hidden and the app stays classic.
public enum Appearance: String, Codable, CaseIterable, Sendable {
    case classic
    case lagoon
}

/// Color theme of the app icon shown in About, Settings and alerts.
public enum AppIconStyle: String, Codable, CaseIterable, Sendable {
    case ocean, graphite, sunset, forest, grape
}

/// A global keyboard shortcut. `modifiers` uses Carbon modifier flags (cmdKey, optionKey, …).
public struct Shortcut: Codable, Equatable, Sendable {
    public var keyCode: UInt32
    public var modifiers: UInt32
    /// Printable key label captured at record time, e.g. "C".
    public var key: String

    public init(keyCode: UInt32, modifiers: UInt32, key: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.key = key
    }

    // Carbon modifier bits (from HIToolbox/Events.h), duplicated so the core stays AppKit/Carbon-free.
    public static let cmdKey: UInt32 = 1 << 8
    public static let shiftKey: UInt32 = 1 << 9
    public static let optionKey: UInt32 = 1 << 11
    public static let controlKey: UInt32 = 1 << 12

    public var displayString: String {
        var s = ""
        if modifiers & Self.controlKey != 0 { s += "⌃" }
        if modifiers & Self.optionKey != 0 { s += "⌥" }
        if modifiers & Self.shiftKey != 0 { s += "⇧" }
        if modifiers & Self.cmdKey != 0 { s += "⌘" }
        return s + key
    }

    static let keyC: UInt32 = 8   // kVK_ANSI_C
    public static let defaultCascadeVisible = Shortcut(keyCode: keyC, modifiers: controlKey | optionKey, key: "C")
    public static let defaultCascadeAll = Shortcut(keyCode: keyC, modifiers: controlKey | optionKey | shiftKey, key: "C")
}

public struct CascadeSettings: Codable, Equatable, Sendable {
    // Window size
    public var sizeMode: SizeMode = .auto
    /// Percent of the group region, used when `sizeMode == .custom`.
    public var widthPercent: Double = 70
    public var heightPercent: Double = 75

    // How much of each window underneath stays visible.
    /// Visible strip along the top of each covered window (the title bar), in points.
    public var revealTop: Double = 34
    /// Visible strip along the left of each covered window, in points.
    public var revealLeft: Double = 34

    // Groups
    /// Group columns per display; 0 means automatic (based on display width).
    public var columns: Int = 1
    public var rows: Int = 1
    public var groupGap: Double = 12
    public var groupingMode: GroupingMode = .application
    /// In application mode, give the space of unused groups to the groups that have windows.
    public var collapseEmptyGroups: Bool = true
    /// Manual mode rules: bundle identifier → group index (0-based).
    public var appGroups: [String: Int] = [:]

    // Displays
    public var displayMode: DisplayMode = .eachDisplay

    // Snapping
    public var dragToSnap: Bool = true
    public var snapModifier: SnapModifier = .shift
    /// ⌃⌥1…⌃⌥9 snap the focused window to group 1…9.
    public var snapHotkeys: Bool = true

    // Window borders
    public var bordersEnabled: Bool = true
    public var borderStyle: BorderStyle = .natural
    /// Border thickness in points.
    public var borderWidth: Double = 3
    /// Used when `borderStyle == .custom`.
    public var borderCustomColor = RGBColor(red: 1.0, green: 0.42, blue: 0.0)

    // Appearance
    public var menuBarIcon: MenuBarIconStyle = .cascade
    public var menuBarIconColor: MenuBarIconColor = .multicolor
    /// Used when `menuBarIconColor == .custom`.
    public var menuBarIconCustomColor = RGBColor(red: 0.55, green: 0.25, blue: 0.95)
    /// Tint a custom menu bar image to match the menu bar (best for single-color artwork).
    public var customIconIsTemplate: Bool = true
    public var appIcon: AppIconStyle = .ocean
    public var appearance: Appearance = .classic

    // Shortcuts
    public var cascadeVisibleShortcut: Shortcut? = .defaultCascadeVisible
    public var cascadeAllShortcut: Shortcut? = .defaultCascadeAll

    public init() {}

    public static let revealRange: ClosedRange<Double> = 0...200
    public static let percentRange: ClosedRange<Double> = 20...100
    public static let maxColumns = 6
    public static let maxRows = 4
    public static let borderWidthRange: ClosedRange<Double> = 1...8

    /// Clamp values loaded from disk or edited in the UI into supported ranges.
    public func sanitized() -> CascadeSettings {
        var s = self
        s.widthPercent = s.widthPercent.clamped(to: Self.percentRange)
        s.heightPercent = s.heightPercent.clamped(to: Self.percentRange)
        s.revealTop = s.revealTop.clamped(to: Self.revealRange)
        s.revealLeft = s.revealLeft.clamped(to: Self.revealRange)
        s.columns = min(max(s.columns, 0), Self.maxColumns)
        s.rows = min(max(s.rows, 1), Self.maxRows)
        s.groupGap = s.groupGap.clamped(to: 0...100)
        s.borderWidth = s.borderWidth.clamped(to: Self.borderWidthRange)
        s.borderCustomColor = RGBColor(red: s.borderCustomColor.red.clamped(to: 0...1),
                                       green: s.borderCustomColor.green.clamped(to: 0...1),
                                       blue: s.borderCustomColor.blue.clamped(to: 0...1))
        s.menuBarIconCustomColor = RGBColor(red: s.menuBarIconCustomColor.red.clamped(to: 0...1),
                                            green: s.menuBarIconCustomColor.green.clamped(to: 0...1),
                                            blue: s.menuBarIconCustomColor.blue.clamped(to: 0...1))
        s.appGroups = s.appGroups.filter { $0.value >= 0 && $0.value < Self.maxColumns * Self.maxRows }
        return s
    }

    // Decode field-by-field so settings saved by older versions (missing keys) still load.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = CascadeSettings()
        sizeMode = (try? c.decode(SizeMode.self, forKey: .sizeMode)) ?? d.sizeMode
        widthPercent = (try? c.decode(Double.self, forKey: .widthPercent)) ?? d.widthPercent
        heightPercent = (try? c.decode(Double.self, forKey: .heightPercent)) ?? d.heightPercent
        revealTop = (try? c.decode(Double.self, forKey: .revealTop)) ?? d.revealTop
        revealLeft = (try? c.decode(Double.self, forKey: .revealLeft)) ?? d.revealLeft
        columns = (try? c.decode(Int.self, forKey: .columns)) ?? d.columns
        rows = (try? c.decode(Int.self, forKey: .rows)) ?? d.rows
        groupGap = (try? c.decode(Double.self, forKey: .groupGap)) ?? d.groupGap
        groupingMode = (try? c.decode(GroupingMode.self, forKey: .groupingMode)) ?? d.groupingMode
        collapseEmptyGroups = (try? c.decode(Bool.self, forKey: .collapseEmptyGroups)) ?? d.collapseEmptyGroups
        appGroups = (try? c.decode([String: Int].self, forKey: .appGroups)) ?? d.appGroups
        displayMode = (try? c.decode(DisplayMode.self, forKey: .displayMode)) ?? d.displayMode
        dragToSnap = (try? c.decode(Bool.self, forKey: .dragToSnap)) ?? d.dragToSnap
        snapModifier = (try? c.decode(SnapModifier.self, forKey: .snapModifier)) ?? d.snapModifier
        snapHotkeys = (try? c.decode(Bool.self, forKey: .snapHotkeys)) ?? d.snapHotkeys
        bordersEnabled = (try? c.decode(Bool.self, forKey: .bordersEnabled)) ?? d.bordersEnabled
        borderStyle = (try? c.decode(BorderStyle.self, forKey: .borderStyle)) ?? d.borderStyle
        borderWidth = (try? c.decode(Double.self, forKey: .borderWidth)) ?? d.borderWidth
        borderCustomColor = (try? c.decode(RGBColor.self, forKey: .borderCustomColor)) ?? d.borderCustomColor
        menuBarIcon = (try? c.decode(MenuBarIconStyle.self, forKey: .menuBarIcon)) ?? d.menuBarIcon
        menuBarIconColor = (try? c.decode(MenuBarIconColor.self, forKey: .menuBarIconColor)) ?? d.menuBarIconColor
        menuBarIconCustomColor = (try? c.decode(RGBColor.self, forKey: .menuBarIconCustomColor)) ?? d.menuBarIconCustomColor
        customIconIsTemplate = (try? c.decode(Bool.self, forKey: .customIconIsTemplate)) ?? d.customIconIsTemplate
        appIcon = (try? c.decode(AppIconStyle.self, forKey: .appIcon)) ?? d.appIcon
        appearance = (try? c.decode(Appearance.self, forKey: .appearance)) ?? d.appearance
        cascadeVisibleShortcut = c.contains(.cascadeVisibleShortcut)
            ? try? c.decodeIfPresent(Shortcut.self, forKey: .cascadeVisibleShortcut) : d.cascadeVisibleShortcut
        cascadeAllShortcut = c.contains(.cascadeAllShortcut)
            ? try? c.decodeIfPresent(Shortcut.self, forKey: .cascadeAllShortcut) : d.cascadeAllShortcut
    }

    // Shortcuts encode explicitly as null when cleared so "no shortcut" survives a reload.
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(sizeMode, forKey: .sizeMode)
        try c.encode(widthPercent, forKey: .widthPercent)
        try c.encode(heightPercent, forKey: .heightPercent)
        try c.encode(revealTop, forKey: .revealTop)
        try c.encode(revealLeft, forKey: .revealLeft)
        try c.encode(columns, forKey: .columns)
        try c.encode(rows, forKey: .rows)
        try c.encode(groupGap, forKey: .groupGap)
        try c.encode(groupingMode, forKey: .groupingMode)
        try c.encode(collapseEmptyGroups, forKey: .collapseEmptyGroups)
        try c.encode(appGroups, forKey: .appGroups)
        try c.encode(displayMode, forKey: .displayMode)
        try c.encode(dragToSnap, forKey: .dragToSnap)
        try c.encode(snapModifier, forKey: .snapModifier)
        try c.encode(snapHotkeys, forKey: .snapHotkeys)
        try c.encode(bordersEnabled, forKey: .bordersEnabled)
        try c.encode(borderStyle, forKey: .borderStyle)
        try c.encode(borderWidth, forKey: .borderWidth)
        try c.encode(borderCustomColor, forKey: .borderCustomColor)
        try c.encode(menuBarIcon, forKey: .menuBarIcon)
        try c.encode(menuBarIconColor, forKey: .menuBarIconColor)
        try c.encode(menuBarIconCustomColor, forKey: .menuBarIconCustomColor)
        try c.encode(customIconIsTemplate, forKey: .customIconIsTemplate)
        try c.encode(appIcon, forKey: .appIcon)
        try c.encode(appearance, forKey: .appearance)
        try c.encode(cascadeVisibleShortcut, forKey: .cascadeVisibleShortcut)
        try c.encode(cascadeAllShortcut, forKey: .cascadeAllShortcut)
    }

    private enum CodingKeys: String, CodingKey {
        case sizeMode, widthPercent, heightPercent, revealTop, revealLeft, columns, rows, groupGap,
             groupingMode, collapseEmptyGroups, appGroups, displayMode, dragToSnap, snapModifier,
             snapHotkeys, bordersEnabled, borderStyle, borderWidth, borderCustomColor, menuBarIcon, menuBarIconColor, menuBarIconCustomColor, customIconIsTemplate, appIcon, appearance, cascadeVisibleShortcut, cascadeAllShortcut
    }
}

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self { min(max(self, range.lowerBound), range.upperBound) }
}
