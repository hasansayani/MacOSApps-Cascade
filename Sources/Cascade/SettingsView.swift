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

    /// Groups available on the main display with the current grid.
    private var groupCount: Int {
        let width = NSScreen.main?.visibleFrame.width ?? 1440
        let columns = settings.columns == 0 ? GroupGrid.autoColumns(forWidth: width) : settings.columns
        return columns * settings.rows
    }

    var body: some View {
        Form {
            Section {
                LayoutPreview(settings: settings, lagoon: lagoon)
                    .frame(height: 190)
                    .frame(maxWidth: .infinity)
                    .padding(lagoon ? 8 : 0)
                    .lagoonGlass(lagoon)
            }

            if LagoonTheme.isSupported {
                Section {
                    Picker("Design", selection: s.appearance) {
                        Text("Classic").tag(CascadeCore.Appearance.classic)
                        Text("Lagoon").tag(CascadeCore.Appearance.lagoon)
                    }
                    .pickerStyle(.segmented)
                } footer: {
                    Text(lagoon
                         ? "Lagoon Glass styles this window, the snap overlay, window borders, and the menu bar and app icons. Switch back to Classic to choose their colors yourself."
                         : "Lagoon restyles Cascade in the Lagoon Glass design: aqua glass, a teal accent and vivid colors.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }

            Section("Window Size") {
                Picker("Size", selection: s.sizeMode) {
                    Text("Fill group").tag(SizeMode.auto)
                    Text("Custom").tag(SizeMode.custom)
                }
                .pickerStyle(.segmented)
                if settings.sizeMode == .custom {
                    PercentSlider(title: "Width", value: s.widthPercent)
                    PercentSlider(title: "Height", value: s.heightPercent)
                } else {
                    Text("Windows grow to fill their group, shrinking as the stack gets deeper.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }

            Section {
                PointSlider(title: "Top (title bar)", value: s.revealTop)
                PointSlider(title: "Left edge", value: s.revealLeft)
            } header: {
                Text("Visible Part of Windows Underneath")
            } footer: {
                Text("How much of each covered window stays visible. 30–40 pt shows the full title bar.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("Cascade Groups") {
                Picker("Columns", selection: s.columns) {
                    Text("Automatic").tag(0)
                    ForEach(1...CascadeSettings.maxColumns, id: \.self) { Text("\($0)").tag($0) }
                }
                Stepper("Rows: \(settings.rows)", value: s.rows, in: 1...CascadeSettings.maxRows)
                PointSlider(title: "Gap", value: s.groupGap, range: 0...60)
                Picker("Group by", selection: s.groupingMode) {
                    Text("Application").tag(GroupingMode.application)
                    Text("Manual").tag(GroupingMode.manual)
                }
                if settings.groupingMode == .application {
                    Toggle("Let used groups take space from empty ones", isOn: s.collapseEmptyGroups)
                } else {
                    AppGroupRules(rules: s.appGroups, groupCount: groupCount)
                }
            }

            Section("Displays") {
                Picker("Cascade", selection: s.displayMode) {
                    Text("Keep windows on their own display").tag(DisplayMode.eachDisplay)
                    Text("Gather all windows onto the display under the pointer").tag(DisplayMode.pointerScreen)
                }
                .labelsHidden()
                .pickerStyle(.radioGroup)
            }

            Section {
                Toggle("Drag a window onto a group to snap it", isOn: s.dragToSnap)
                if settings.dragToSnap {
                    Picker("While holding", selection: s.snapModifier) {
                        Text("⇧ Shift").tag(SnapModifier.shift)
                        Text("⌃ Control").tag(SnapModifier.control)
                        Text("⌥ Option").tag(SnapModifier.option)
                        Text("⌘ Command").tag(SnapModifier.command)
                    }
                }
                Toggle("⌃⌥1 – ⌃⌥9 snap the focused window to group 1–9", isOn: s.snapHotkeys)
            } header: {
                Text("Snapping")
            } footer: {
                Text("A snapped window stays in its group until it closes or you choose Reset Snapped Windows.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section {
                LabeledContent("Cascade visible windows") {
                    ShortcutRecorder(shortcut: s.cascadeVisibleShortcut)
                }
                LabeledContent("Cascade all windows") {
                    ShortcutRecorder(shortcut: s.cascadeAllShortcut)
                }
            } header: {
                Text("Keyboard Shortcuts")
            } footer: {
                if !HotKeys.failed.isEmpty {
                    Text("Unavailable (in use by another app): \(HotKeys.failed.joined(separator: ", "))")
                        .font(.caption).foregroundStyle(.orange)
                }
            }

            Section {
                Toggle("Outline each app's windows in its own color", isOn: s.bordersEnabled)
                if settings.bordersEnabled && !lagoon {
                    Picker("Style", selection: s.borderStyle) {
                        Text("Icon colors").tag(BorderStyle.natural)
                        Text("Vibrant").tag(BorderStyle.vibrant)
                        Text("High contrast").tag(BorderStyle.highContrast)
                        Text("One color").tag(BorderStyle.custom)
                    }
                    .pickerStyle(.segmented)
                    if settings.borderStyle == .custom {
                        ColorPicker("Border color", selection: colorBinding($store.settings.borderCustomColor),
                                    supportsOpacity: false)
                    }
                }
                if settings.bordersEnabled {
                    PointSlider(title: "Thickness", value: s.borderWidth, range: CascadeSettings.borderWidthRange)
                    if let borders { BorderSwatches(borders: borders) }
                }
            } header: {
                Text("Window Borders")
            } footer: {
                Text(borderFooter).font(.caption).foregroundStyle(.secondary)
            }

            Section {
                MenuBarIconPicker(selection: s.menuBarIcon, customTemplate: s.customIconIsTemplate,
                                  color: settings.menuBarIconColor, theme: settings.appIcon,
                                  customColor: settings.menuBarIconCustomColor, lagoon: lagoon)
                if settings.menuBarIcon != .custom && !lagoon {
                    IconColorPicker(selection: s.menuBarIconColor, style: settings.menuBarIcon,
                                    theme: settings.appIcon, customColor: s.menuBarIconCustomColor)
                }
                if !lagoon { AppIconPicker(selection: s.appIcon) }
            } header: {
                Text("Appearance")
            } footer: {
                Text(lagoon
                     ? "Lagoon sets the icon colors and the app icon. Finder keeps the original icon."
                     : "The app icon theme shows in About, Settings and alerts. Finder keeps the original icon.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("General") {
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
        .formStyle(.grouped)
        .tint(lagoon ? Color.lagoonAccent : nil)
        .scrollContentBackground(lagoon ? .hidden : .automatic)
        .background(lagoon ? Color.lagoonGround : Color.clear)
        .frame(width: 520)
        .frame(minHeight: 560)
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
    @Binding var selection: MenuBarIconStyle
    @Binding var customTemplate: Bool
    var color: MenuBarIconColor = .monochrome
    var theme: AppIconStyle = .ocean
    var customColor = CascadeSettings().menuBarIconCustomColor
    /// Preview the shapes in Lagoon colors.
    var lagoon = false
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
                    RoundedRectangle(cornerRadius: 7).fill(Color.primary.opacity(0.05))
                    icon(style)
                }
                .frame(height: 36)
                .overlay(RoundedRectangle(cornerRadius: 7)
                    .strokeBorder(selected ? Color.accentColor : Color.secondary.opacity(0.25), lineWidth: selected ? 2 : 1))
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
                ? MenuBarIcons.image(style, palette: MenuBarIcons.Palette(accents: LagoonTheme.menuBarAccents),
                                     customTemplate: customTemplate)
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
                    .strokeBorder(selected ? Color.accentColor : Color.secondary.opacity(0.25), lineWidth: selected ? 2 : 1))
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
                                    .strokeBorder(selected ? Color.accentColor : .clear, lineWidth: 2))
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
