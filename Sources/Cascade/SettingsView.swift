import SwiftUI
import AppKit
import CascadeCore
import ServiceManagement

struct SettingsView: View {
    @ObservedObject var store: SettingsStore
    var borders: BorderController? = nil
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?

    private var s: Binding<CascadeSettings> { $store.settings }
    private var settings: CascadeSettings { store.settings }
    /// Lagoon Glass appearance in effect (only possible on macOS 26 and later).
    private var lagoon: Bool { LagoonTheme.isActive(settings) }

    /// "Automatic" (0), then 1…maxColumns.
    private static let columnOptions: [(String, Int)] =
        [("Automatic", 0)] + (1...CascadeSettings.maxColumns).map { (String($0), $0) }
    private static let columnLagoonLabels: [String] = ["Auto"] + (1...CascadeSettings.maxColumns).map { String($0) }

    /// Groups available on the main display with the current grid.
    private var groupCount: Int {
        let width = NSScreen.main?.visibleFrame.width ?? 1440
        let columns = settings.columns == 0 ? GroupGrid.autoColumns(forWidth: width) : settings.columns
        return columns * settings.rows
    }

    var body: some View {
        Group {
            if lagoon {
                // Lagoon: Liquid Glass cards on the aqua ground, with Lagoon controls (see LagoonSettingsStyle).
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        LagoonHeader(settings: settings)
                        sections
                    }
                    .padding(20)
                }
                .modifier(LagoonSettingsStyle())
                .background(Color.lagoonGround.ignoresSafeArea())
            } else {
                Form { sections }
                    .formStyle(.grouped)
            }
        }
        .environment(\.lagoon, lagoon)
        .frame(width: 520)
        .frame(minHeight: 560)
    }

    /// Every section, shared by both looks: `SettingsSection` is a Form section in Classic and a glass
    /// card in Lagoon; `ChoicePicker` is a system picker in Classic and a Lagoon control in Lagoon.
    @ViewBuilder private var sections: some View {
        Group {
            SettingsSection {
                LayoutPreview(settings: settings, lagoon: lagoon)
                    .frame(height: 190)
                    .frame(maxWidth: .infinity)
            }

            if LagoonTheme.isSupported {
                SettingsSection(title: lagoon ? "Design" : nil, footer: lagoon
                    ? "Lagoon Glass styles this window, the menu bar menu, the snap overlay, window borders, and the menu bar and app icons. Switch back to Classic to choose their colors yourself."
                    : "Lagoon restyles Cascade in the Lagoon Glass design: aqua glass, a teal accent and vivid colors.") {
                    ChoicePicker("Design", selection: s.appearance, style: .segmented,
                                 options: [("Classic", .classic), ("Lagoon", .lagoon)])
                }
            }

            SettingsSection(title: "Window Size") {
                ChoicePicker("Size", selection: s.sizeMode, style: .segmented,
                             options: [("Fill group", .auto), ("Custom", .custom)])
                if settings.sizeMode == .custom {
                    PercentSlider(title: "Width", value: s.widthPercent)
                    PercentSlider(title: "Height", value: s.heightPercent)
                } else {
                    Text("Windows grow to fill their group, shrinking as the stack gets deeper.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }

            SettingsSection(title: "Visible Part of Windows Underneath",
                            footer: "How much of each covered window stays visible. 30–40 pt shows the full title bar.") {
                PointSlider(title: "Top (title bar)", value: s.revealTop)
                PointSlider(title: "Left edge", value: s.revealLeft)
            }

            SettingsSection(title: "Cascade Groups") {
                ChoicePicker("Columns", selection: s.columns, options: Self.columnOptions,
                             lagoonLabels: Self.columnLagoonLabels)
                Stepper("Rows: \(settings.rows)", value: s.rows, in: 1...CascadeSettings.maxRows)
                PointSlider(title: "Gap", value: s.groupGap, range: 0...60)
                ChoicePicker("Group by", selection: s.groupingMode,
                             options: [("Application", .application), ("Manual", .manual)])
                if settings.groupingMode == .application {
                    Toggle("Let used groups take space from empty ones", isOn: s.collapseEmptyGroups)
                } else {
                    AppGroupRules(rules: s.appGroups, groupCount: groupCount)
                }
            }

            SettingsSection(title: "Displays") {
                ChoicePicker("Cascade", selection: s.displayMode, style: .radio,
                             options: [("Keep windows on their own display", .eachDisplay),
                                       ("Gather all windows onto the display under the pointer", .pointerScreen)])
            }
        }
        Group {
            SettingsSection(title: "Snapping",
                            footer: "A snapped window stays in its group until it closes or you choose Reset Snapped Windows.") {
                Toggle("Drag a window onto a group to snap it", isOn: s.dragToSnap)
                if settings.dragToSnap {
                    ChoicePicker("While holding", selection: s.snapModifier,
                                 options: [("⇧ Shift", .shift), ("⌃ Control", .control), ("⌥ Option", .option),
                                           ("⌘ Command", .command)])
                }
                Toggle("⌃⌥1 – ⌃⌥9 snap the focused window to group 1–9", isOn: s.snapHotkeys)
            }

            SettingsSection(title: "Keyboard Shortcuts",
                            footer: HotKeys.failed.isEmpty ? nil
                                : "Unavailable (in use by another app): \(HotKeys.failed.joined(separator: ", "))",
                            footerIsWarning: true) {
                LabeledContent("Cascade visible windows") {
                    ShortcutRecorder(shortcut: s.cascadeVisibleShortcut)
                }
                LabeledContent("Cascade all windows") {
                    ShortcutRecorder(shortcut: s.cascadeAllShortcut)
                }
            }

            SettingsSection(title: "Window Borders", footer: borderFooter) {
                Toggle("Outline each app's windows in its own color", isOn: s.bordersEnabled)
                if settings.bordersEnabled && !lagoon {
                    ChoicePicker("Style", selection: s.borderStyle, style: .segmented,
                                 options: [("Icon colors", .natural), ("Vibrant", .vibrant),
                                           ("High contrast", .highContrast), ("One color", .custom)])
                    if settings.borderStyle == .custom {
                        ColorPicker("Border color", selection: colorBinding($store.settings.borderCustomColor),
                                    supportsOpacity: false)
                    }
                }
                if settings.bordersEnabled {
                    PointSlider(title: "Thickness", value: s.borderWidth, range: CascadeSettings.borderWidthRange)
                    if let borders { BorderSwatches(borders: borders) }
                }
            }

            SettingsSection(title: "Appearance", footer: lagoon
                ? "Lagoon sets the icon colors and the app icon. Finder keeps the original icon."
                : "The app icon theme shows in About, Settings and alerts. Finder keeps the original icon.") {
                MenuBarIconPicker(selection: s.menuBarIcon, customTemplate: s.customIconIsTemplate,
                                  color: settings.menuBarIconColor, theme: settings.appIcon,
                                  customColor: settings.menuBarIconCustomColor)
                if settings.menuBarIcon != .custom && !lagoon {
                    IconColorPicker(selection: s.menuBarIconColor, style: settings.menuBarIcon,
                                    theme: settings.appIcon, customColor: s.menuBarIconCustomColor)
                }
                if !lagoon { AppIconPicker(selection: s.appIcon) }
            }

            SettingsSection(title: "General") {
                Toggle("Launch at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { enabled in setLaunchAtLogin(enabled) }
                if let loginError {
                    Text(loginError).font(.caption).foregroundStyle(.red)
                }
                HStack {
                    Text("Cascade \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Restore Defaults") { store.resetToDefaults() }
                }
            }
        }
    }

    private var borderFooter: String {
        if lagoon { return "Lagoon colors, matched to each app's icon. Apps in use always get different colors." }
        switch settings.borderStyle {
        case .natural: return "Each app's color is taken from its icon. Apps in use always get clearly different colors."
        case .vibrant: return "Icon colors at full strength with a soft glow, for maximum visibility."
        case .highContrast: return "Icon colors on a dark band, readable over light and dark backgrounds alike."
        case .custom: return "Every app's windows get the same color."
        }
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginError = nil
        } catch {
            loginError = error.localizedDescription
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}

private struct PercentSlider: View {
    let title: String
    @Binding var value: Double

    var body: some View {
        LabeledContent(title) {
            HStack {
                Slider(value: $value, in: CascadeSettings.percentRange, step: 1)
                Text("\(Int(value))%").monospacedDigit().frame(width: 44, alignment: .trailing)
            }
        }
    }
}

private struct PointSlider: View {
    let title: String
    @Binding var value: Double
    var range: ClosedRange<Double> = 0...120

    var body: some View {
        LabeledContent(title) {
            HStack {
                Slider(value: $value, in: range, step: 1)
                Text("\(Int(value)) pt").monospacedDigit().frame(width: 52, alignment: .trailing)
            }
        }
    }
}

/// The colors currently assigned to apps with windows on screen.
private struct BorderSwatches: View {
    let borders: BorderController
    @State private var colors: [(name: String, color: NSColor)] = []

    var body: some View {
        Group {
            if !colors.isEmpty {
                LabeledContent("In use") {
                    HStack(spacing: 10) {
                        ForEach(Array(colors.prefix(8).enumerated()), id: \.offset) { _, entry in
                            HStack(spacing: 4) {
                                RoundedRectangle(cornerRadius: 3).fill(Color(nsColor: entry.color)).frame(width: 12, height: 12)
                                Text(entry.name).font(.caption).lineLimit(1)
                            }
                        }
                    }
                }
            }
        }
        .onAppear { colors = borders.currentColors }
        .onReceive(NotificationCenter.default.publisher(for: BorderController.colorsDidChange)) { _ in
            colors = borders.currentColors
        }
    }
}

/// Grid of menu bar icon designs, macOS symbols, and a custom image.
private struct MenuBarIconPicker: View {
    /// Lagoon: the shapes are previewed in Lagoon colors.
    @Environment(\.lagoon) private var lagoon
    @Binding var selection: MenuBarIconStyle
    @Binding var customTemplate: Bool
    var color: MenuBarIconColor = .monochrome
    var theme: AppIconStyle = .ocean
    var customColor = CascadeSettings().menuBarIconCustomColor
    /// Bumped when a new custom image is chosen so tiles redraw.
    @State private var customRevision = 0

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 5)

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Menu bar icon")
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(MenuBarIconStyle.allCases, id: \.self) { style in tile(style) }
            }
            .id(customRevision)
            if selection == .custom {
                HStack {
                    Button("Choose Image…") { CustomIconStore.choose() }
                    Spacer()
                    Toggle("Match menu bar color", isOn: $customTemplate)
                        .help("Turn off for full-color artwork. Turn on for single-color icons, which then adapt to light and dark menu bars.")
                }
            }
        }
        .padding(.vertical, 4)
        .onReceive(NotificationCenter.default.publisher(for: CustomIconStore.didChange)) { _ in customRevision += 1 }
    }

    private func tile(_ style: MenuBarIconStyle) -> some View {
        let selected = selection == style
        return Button {
            if style == .custom && CustomIconStore.load() == nil {
                if CustomIconStore.choose() { selection = .custom }
            } else {
                selection = style
            }
        } label: {
            VStack(spacing: 4) {
                ZStack {
                    RoundedRectangle(cornerRadius: 7).fill(lagoon ? Color.lagoonGlassFill : Color.primary.opacity(0.05))
                    icon(style)
                }
                .frame(height: 36)
                .overlay(RoundedRectangle(cornerRadius: 7)
                    .strokeBorder(selected ? (lagoon ? Color.lagoonAccent : Color.accentColor) : Color.secondary.opacity(0.25), lineWidth: selected ? 2 : 1))
                Text(MenuBarIcons.title(style))
                    .font(.caption2)
                    .foregroundStyle(selected ? .primary : .secondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(MenuBarIcons.title(style)) menu bar icon")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder private func icon(_ style: MenuBarIconStyle) -> some View {
        if style == .custom && CustomIconStore.load() == nil {
            Image(systemName: "plus").foregroundStyle(.secondary)
        } else {
            let image = lagoon && style != .custom
                ? MenuBarIcons.lagoonImage(style, customTemplate: customTemplate)
                : MenuBarIcons.image(style, color: color, theme: theme, customColor: customColor,
                                     customTemplate: customTemplate)
            Image(nsImage: image)
                .renderingMode(image.isTemplate ? .template : .original)
                .foregroundStyle(.primary)
        }
    }
}

/// Color schemes for the menu bar icon, previewed on light and dark menu bar strips, plus a custom color.
private struct IconColorPicker: View {
    @Environment(\.lagoon) private var lagoon
    @Binding var selection: MenuBarIconColor
    let style: MenuBarIconStyle
    let theme: AppIconStyle
    @Binding var customColor: CascadeCore.RGBColor

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Icon color")
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(MenuBarIconColor.allCases, id: \.self) { tile($0) }
            }
            if selection == .custom {
                ColorPicker("Custom color", selection: colorBinding($customColor), supportsOpacity: false)
            }
        }
        .padding(.vertical, 4)
    }

    private func tile(_ scheme: MenuBarIconColor) -> some View {
        let selected = selection == scheme
        let image = MenuBarIcons.image(style == .custom ? .cascade : style, color: scheme, theme: theme,
                                       customColor: customColor)
        return Button { selection = scheme } label: {
            VStack(spacing: 4) {
                // The same icon on a light and a dark menu bar strip.
                HStack(spacing: 0) {
                    ForEach([false, true], id: \.self) { dark in
                        ZStack {
                            Rectangle().fill(dark ? Color(white: 0.16) : Color(white: 0.93))
                            Image(nsImage: image)
                                .renderingMode(image.isTemplate ? .template : .original)
                                .foregroundStyle(dark ? Color.white : Color.black)
                        }
                    }
                }
                .frame(height: 30)
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(selected ? (lagoon ? Color.lagoonAccent : Color.accentColor) : Color.secondary.opacity(0.25), lineWidth: selected ? 2 : 1))
                Text(MenuBarIcons.title(scheme))
                    .font(.caption2)
                    .foregroundStyle(selected ? .primary : .secondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(MenuBarIcons.title(scheme)) icon color")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Row of app icon color themes.
private struct AppIconPicker: View {
    @Environment(\.lagoon) private var lagoon
    @Binding var selection: AppIconStyle

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("App icon")
            HStack(spacing: 0) {
                ForEach(AppIconStyle.allCases, id: \.self) { style in
                    let selected = selection == style
                    Button { selection = style } label: {
                        VStack(spacing: 4) {
                            Image(nsImage: AppIconRenderer.image(style, size: 128))
                                .resizable()
                                .frame(width: 52, height: 52)
                                .padding(3)
                                .overlay(RoundedRectangle(cornerRadius: 14)
                                    .strokeBorder(selected ? (lagoon ? Color.lagoonAccent : Color.accentColor) : .clear, lineWidth: 2))
                            Text(AppIconRenderer.title(style))
                                .font(.caption2)
                                .foregroundStyle(selected ? .primary : .secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(AppIconRenderer.title(style)) app icon")
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
        .padding(.vertical, 4)
    }
}

/// Bridges a stored sRGB color to a SwiftUI color picker.
///
/// Converting Color → NSColor → sRGB and back is not exact, and ColorPicker reports the color it was
/// given back through `set`. Writing those tiny differences would change the settings, redraw the
/// view, and loop forever (pegging the CPU). Changes smaller than one 8-bit step are ignored.
private func colorBinding(_ stored: Binding<CascadeCore.RGBColor>) -> Binding<Color> {
    Binding(
        get: { Color(.sRGB, red: stored.wrappedValue.red, green: stored.wrappedValue.green, blue: stored.wrappedValue.blue) },
        set: { color in
            guard let c = NSColor(color).usingColorSpace(.sRGB) else { return }
            let new = CascadeCore.RGBColor(red: Double(c.redComponent), green: Double(c.greenComponent), blue: Double(c.blueComponent))
            let old = stored.wrappedValue
            let step = 1.0 / 255
            guard abs(new.red - old.red) > step || abs(new.green - old.green) > step || abs(new.blue - old.blue) > step else { return }
            stored.wrappedValue = new
        })
}

/// Manual mode: pin running apps (and apps with existing rules) to groups.
private struct AppGroupRules: View {
    @Binding var rules: [String: Int]
    let groupCount: Int
    /// Built once and refreshed when apps launch or quit, not on every redraw (it queries LaunchServices).
    @State private var apps: [AppRow] = []

    private struct AppRow: Identifiable {
        let id: String
        let name: String
        let icon: NSImage?
    }

    private func loadApps() -> [AppRow] {
        var rows: [String: AppRow] = [:]
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
            guard let id = app.bundleIdentifier, id != Bundle.main.bundleIdentifier else { continue }
            rows[id] = AppRow(id: id, name: app.localizedName ?? id, icon: app.icon)
        }
        for id in rules.keys where rows[id] == nil {
            let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
            rows[id] = AppRow(id: id, name: url.map { FileManager.default.displayName(atPath: $0.path) } ?? id,
                              icon: url.map { NSWorkspace.shared.icon(forFile: $0.path) })
        }
        return rows.values.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        Text("Pin apps to groups. Unpinned apps are balanced across the remaining space.")
            .font(.caption).foregroundStyle(.secondary)
            .onAppear { apps = loadApps() }
        ForEach(apps) { app in
            Picker(selection: Binding(
                get: { rules[app.id] ?? -1 },
                set: { rules[app.id] = $0 < 0 ? nil : $0 }
            )) {
                Text("Automatic").tag(-1)
                ForEach(0..<max(groupCount, (rules[app.id] ?? 0) + 1), id: \.self) { Text("Group \($0 + 1)").tag($0) }
            } label: {
                HStack {
                    if let icon = app.icon { Image(nsImage: icon).resizable().frame(width: 18, height: 18) }
                    Text(app.name)
                }
            }
        }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didLaunchApplicationNotification)) { _ in
            apps = loadApps()
        }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didTerminateApplicationNotification)) { _ in
            apps = loadApps()
        }
    }
}

/// Miniature of the main display showing groups and sample cascades with the current settings.
private struct LayoutPreview: View {
    let settings: CascadeSettings
    var lagoon = false

    private static let apps = [("Safari", 3), ("Xcode", 2), ("Mail", 2), ("Notes", 1), ("Terminal", 2), ("Music", 1)]
    private static let samples: [PlanWindow] = {
        var result: [PlanWindow] = []
        var z = 0
        for (app, count) in Self.apps {
            for _ in 0..<count {
                result.append(PlanWindow(windowID: nil, appKey: app, bundleID: app, zRank: z))
                z += 1
            }
        }
        return result
    }()

    private static let palette: [Color] = [.blue, .orange, .green, .purple, .pink, .teal]
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Canvas { context, size in
            let screen = NSScreen.main?.visibleFrame.size ?? CGSize(width: 1512, height: 920)
            let area = CGRect(origin: .zero, size: screen)
            let scale = min(size.width / screen.width, size.height / screen.height)
            let offset = CGPoint(x: (size.width - screen.width * scale) / 2, y: (size.height - screen.height * scale) / 2)
            func map(_ r: CGRect) -> CGRect {
                CGRect(x: offset.x + r.minX * scale, y: offset.y + r.minY * scale,
                       width: r.width * scale, height: r.height * scale)
            }

            let dark = colorScheme == .dark
            let mode = Lagoon.mode(dark: dark)
            context.fill(Path(roundedRect: map(area), cornerRadius: lagoon ? 10 : 6),
                         with: .color(lagoon ? Color(nsColor: LagoonTheme.color(mode.ground)) : .secondary.opacity(0.12)))
            let plan = Planner.plan(windows: Self.samples, area: area, settings: settings)
            for target in plan.dropTargets {
                context.stroke(Path(roundedRect: map(target.region), cornerRadius: lagoon ? 6 : 4),
                               with: .color(lagoon ? Color(nsColor: LagoonTheme.color(mode.ink)).opacity(0.6) : .secondary.opacity(0.5)),
                               style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            }
            for group in plan.groups {
                for (index, frame) in zip(group.windows, group.frames) {
                    let r = map(frame)
                    let appIndex = Self.apps.firstIndex { $0.0 == Self.samples[index].appKey } ?? 0
                    let color = lagoon ? Color(nsColor: LagoonTheme.palette(appIndex, dark: dark))
                                       : Self.palette[appIndex % Self.palette.count]
                    let shape = Path(roundedRect: r, cornerRadius: lagoon ? 4 : 3)
                    if lagoon {
                        // Frosted glass windows with a bright rim.
                        context.fill(shape, with: .color(dark ? Color(white: 0.16) : Color(white: 0.97)))
                        context.fill(shape, with: .color(Color.white.opacity(mode.glassOpacity)))
                    } else {
                        context.fill(shape, with: .color(Color(nsColor: .windowBackgroundColor)))
                    }
                    context.fill(Path(CGRect(x: r.minX, y: r.minY, width: r.width, height: min(r.height, 6))),
                                 with: .color(color.opacity(0.85)))
                    context.stroke(shape, with: .color(lagoon ? Color.white.opacity(mode.edgeOpacity) : .primary.opacity(0.35)),
                                   lineWidth: 0.75)
                }
            }
        }
        .accessibilityLabel("Preview of the cascade layout")
    }
}

// MARK: - Shortcut recorder

struct ShortcutRecorder: NSViewRepresentable {
    @Binding var shortcut: Shortcut?

    func makeNSView(context: Context) -> RecorderButton {
        let button = RecorderButton()
        button.onChange = { shortcut = $0 }
        button.shortcut = shortcut
        return button
    }

    func updateNSView(_ button: RecorderButton, context: Context) {
        button.onChange = { shortcut = $0 }
        if !button.isRecording { button.shortcut = shortcut }
        // Lagoon: a teal-tinted button with ink text, like the other Lagoon buttons.
        let lagoon = context.environment.lagoon
        button.bezelColor = lagoon ? LagoonTheme.accentSoft : nil
        button.contentTintColor = lagoon ? LagoonTheme.ink : nil
    }
}

extension Notification.Name {
    /// Posted with `object: Bool` when shortcut recording starts (true) or ends (false).
    static let shortcutRecording = Notification.Name("CascadeShortcutRecording")
}

final class RecorderButton: NSButton {
    var onChange: ((Shortcut?) -> Void)?
    var shortcut: Shortcut? { didSet { refresh() } }
    private(set) var isRecording = false { didSet { refresh() } }

    init() {
        super.init(frame: .zero)
        bezelStyle = .rounded
        setButtonType(.momentaryPushIn)
        target = self
        action = #selector(toggle)
        widthAnchor.constraint(greaterThanOrEqualToConstant: 130).isActive = true
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override var acceptsFirstResponder: Bool { true }

    @objc private func toggle() {
        isRecording ? stopRecording() : startRecording()
    }

    private func startRecording() {
        isRecording = true
        window?.makeFirstResponder(self)
        NotificationCenter.default.post(name: .shortcutRecording, object: true)
    }

    private func stopRecording() {
        guard isRecording else { return }
        isRecording = false
        NotificationCenter.default.post(name: .shortcutRecording, object: false)
    }

    override func resignFirstResponder() -> Bool {
        stopRecording()
        return super.resignFirstResponder()
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard isRecording else { return super.performKeyEquivalent(with: event) }
        keyDown(with: event)
        return true
    }

    override func keyDown(with event: NSEvent) {
        guard isRecording else { return super.keyDown(with: event) }
        let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
        switch Int(event.keyCode) {
        case 53 where flags.isEmpty:                 // Esc cancels
            stopRecording()
        case 51 where flags.isEmpty, 117 where flags.isEmpty:   // Delete clears
            shortcut = nil
            onChange?(nil)
            stopRecording()
        default:
            // Require a "real" modifier so plain typing can't be hijacked.
            guard !flags.intersection([.command, .option, .control]).isEmpty else { NSSound.beep(); return }
            let recorded = Shortcut(keyCode: UInt32(event.keyCode), modifiers: HotKeys.carbonModifiers(flags),
                                    key: HotKeys.keyLabel(keyCode: event.keyCode, characters: event.charactersIgnoringModifiers))
            shortcut = recorded
            onChange?(recorded)
            stopRecording()
        }
    }

    private func refresh() {
        title = isRecording ? "Type shortcut…" : (shortcut?.displayString ?? "Click to record")
        toolTip = "Click, then press a shortcut. Esc cancels, Delete clears."
    }
}

// MARK: - Classic / Lagoon building blocks

private struct LagoonKey: EnvironmentKey { static let defaultValue = false }

extension EnvironmentValues {
    /// Whether the Lagoon appearance is drawing this view (set by `SettingsView`).
    var lagoon: Bool {
        get { self[LagoonKey.self] }
        set { self[LagoonKey.self] = newValue }
    }
}

/// A Form section in Classic; a titled Liquid Glass card in Lagoon.
private struct SettingsSection<Content: View>: View {
    var title: String? = nil
    var footer: String? = nil
    var footerIsWarning = false
    @ViewBuilder var content: Content
    @Environment(\.lagoon) private var lagoon

    var body: some View {
        if lagoon {
            VStack(alignment: .leading, spacing: 8) {
                if let title {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(Color.lagoonInk)
                        .padding(.horizontal, 6)
                }
                VStack(alignment: .leading, spacing: 14) { content }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .lagoonGlass(true)
                if let footer { footerText(footer).padding(.horizontal, 6) }
            }
        } else {
            Section {
                content
            } header: {
                if let title { Text(title) }
            } footer: {
                if let footer { footerText(footer) }
            }
        }
    }

    private func footerText(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(footerIsWarning ? AnyShapeStyle(Color.orange) : AnyShapeStyle(.secondary))
    }
}

/// One choice among a few values. Classic: the system picker (`.menu`, `.segmented` or `.radio`).
/// Lagoon: a capsule segmented control, or a list of radio rows for long labels.
private struct ChoicePicker<Value: Hashable>: View {
    enum Style { case menu, segmented, radio }

    let title: String
    @Binding var selection: Value
    var style: Style = .menu
    let options: [(String, Value)]
    /// Shorter labels for the Lagoon segmented control (e.g. "Auto" for "Automatic").
    var lagoonLabels: [String]? = nil
    @Environment(\.lagoon) private var lagoon

    init(_ title: String, selection: Binding<Value>, style: Style = .menu, options: [(String, Value)],
         lagoonLabels: [String]? = nil) {
        self.title = title
        self._selection = selection
        self.style = style
        self.options = options
        self.lagoonLabels = lagoonLabels
    }

    var body: some View {
        if lagoon {
            if style == .radio { lagoonRadio } else { lagoonSegmented }
        } else {
            classic
        }
    }

    @ViewBuilder private var classic: some View {
        let picker = Picker(title, selection: $selection) {
            ForEach(options.indices, id: \.self) { i in Text(options[i].0).tag(options[i].1) }
        }
        switch style {
        case .menu: picker
        case .segmented: picker.pickerStyle(.segmented)
        case .radio: picker.labelsHidden().pickerStyle(.radioGroup)
        }
    }

    private var lagoonSegmented: some View {
        HStack(spacing: 12) {
            Text(title)
            Spacer(minLength: 0)
            HStack(spacing: 2) {
                ForEach(options.indices, id: \.self) { i in
                    let on = options[i].1 == selection
                    Button { selection = options[i].1 } label: {
                        Text(lagoonLabels?[i] ?? options[i].0)
                            .font(.callout.weight(on ? .semibold : .regular))
                            .lineLimit(1)
                            .padding(.horizontal, 10)
                            .frame(minHeight: 26)
                            .foregroundColor(on ? Color.lagoonOnAccent : nil)
                            .background(Capsule().fill(on ? Color.lagoonAccent : Color.clear))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(options[i].0)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .padding(3)
            .background(Capsule().fill(Color.lagoonTrack))
            .fixedSize()
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }

    private var lagoonRadio: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(options.indices, id: \.self) { i in
                let on = options[i].1 == selection
                Button { selection = options[i].1 } label: {
                    HStack(spacing: 10) {
                        ZStack {
                            Circle().strokeBorder(on ? Color.lagoonAccent : Color.lagoonTrack, lineWidth: 2)
                            if on { Circle().fill(Color.lagoonAccent).padding(4) }
                        }
                        .frame(width: 18, height: 18)
                        Text(options[i].0)
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}

/// Lagoon controls for everything inside the glass cards: teal switches and capsule buttons, the
/// teal accent for sliders, steppers and pickers, and Lagoon text colors.
private struct LagoonSettingsStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .toggleStyle(LagoonSwitchStyle())
            .buttonStyle(LagoonButtonStyle())
            .tint(Color.lagoonAccent)
            .foregroundStyle(Color.lagoonText)
    }
}

/// A teal capsule switch on the right of its label; the whole row toggles it.
private struct LagoonSwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: 12) {
                configuration.label
                Spacer(minLength: 0)
                Capsule()
                    .fill(configuration.isOn ? Color.lagoonAccent : Color.lagoonTrack)
                    .frame(width: 40, height: 24)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle()
                            .fill(Color.white)
                            .shadow(color: .black.opacity(0.18), radius: 1.5, y: 0.5)
                            .padding(2)
                    }
                    .animation(.easeOut(duration: 0.15), value: configuration.isOn)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(configuration.isOn ? "On" : "Off")
    }
}

/// A capsule button: glass-tinted, with a teal edge; dims while pressed.
private struct LagoonButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.callout.weight(.semibold))
            .foregroundStyle(Color.lagoonInk)
            .padding(.horizontal, 14)
            .frame(minHeight: 28)
            .background(Capsule().fill(Color.lagoonGlassFill))
            .overlay(Capsule().strokeBorder(Color.lagoonAccent.opacity(0.6), lineWidth: 1))
            .opacity(configuration.isPressed ? 0.6 : 1)
            .contentShape(Capsule())
    }
}

/// Top of the Lagoon Settings window: the Lagoon app icon, name and version.
private struct LagoonHeader: View {
    let settings: CascadeSettings

    var body: some View {
        HStack(spacing: 14) {
            Image(nsImage: AppIconRenderer.image(for: settings, size: 128))
                .resizable()
                .frame(width: 52, height: 52)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Cascade").font(.title2.weight(.bold))
                Text("Lagoon Glass · version \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 6)
    }
}
