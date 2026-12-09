import Cocoa
import SwiftUI
import CascadeCore

// The menu bar menu in the Lagoon appearance. A system menu's background, font and highlight can't
// be restyled, so with Lagoon on the status item opens this Liquid Glass panel instead. It offers the
// same actions as the native menu (built in AppDelegate.menuNeedsUpdate), with chips for the group
// choices. The panel never activates Cascade, so "snap the focused window" still means the window
// the user was working in.

/// What the menu shows, captured each time it opens.
struct LagoonMenuState {
    var trusted: Bool
    var visibleShortcut: String?
    var allShortcut: String?
    /// Snap targets on the display under the pointer (at most 9).
    var groupCount: Int
    var snapHotkeys: Bool
    var columns: Int
    var rows: Int
    var grouping: GroupingMode
    var borders: Bool
    var launchAtLogin: Bool
}

/// What the menu's rows do: the same actions as the native menu.
struct LagoonMenuActions {
    var grantAccess: () -> Void
    var cascadeVisible: () -> Void
    var cascadeAll: () -> Void
    var snap: (Int) -> Void
    var resetSnaps: () -> Void
    var setLayout: (_ columns: Int, _ rows: Int) -> Void
    var setGrouping: (GroupingMode) -> Void
    var toggleBorders: () -> Void
    var toggleLogin: () -> Void
    var openSettings: () -> Void
    var about: () -> Void
    var quit: () -> Void
}

/// Shows and hides the panel under the status item, like a menu: it closes after any action, on Esc,
/// and on a click anywhere else. ⌘, opens Settings and ⌘Q quits while it is open.
final class LagoonMenuPanel {
    private var panel: NSPanel?
    private var monitors: [Any] = []
    private weak var button: NSStatusBarButton?

    var isShown: Bool { panel?.isVisible == true }

    func toggle(below button: NSStatusBarButton, state: LagoonMenuState, actions: LagoonMenuActions) {
        if isShown { close() } else { show(below: button, state: state, actions: actions) }
    }

    func show(below button: NSStatusBarButton, state: LagoonMenuState, actions: LagoonMenuActions) {
        guard let statusWindow = button.window else { return }
        let view = LagoonMenuView(state: state, actions: actions) { [weak self] action in self?.perform(action) }
        let hosting = NSHostingView(rootView: view)
        let size = hosting.fittingSize
        hosting.frame = NSRect(origin: .zero, size: size)

        let panel = self.panel ?? makePanel()
        self.panel = panel
        panel.contentView = hosting

        // Just below the status item, kept inside the screen.
        let anchor = statusWindow.convertToScreen(button.convert(button.bounds, to: nil))
        var origin = NSPoint(x: anchor.minX, y: anchor.minY - size.height - 4)
        if let visible = (statusWindow.screen ?? NSScreen.main)?.visibleFrame {
            origin.x = min(max(origin.x, visible.minX + 6), visible.maxX - size.width - 6)
        }
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
        panel.makeKeyAndOrderFront(nil)
        panel.invalidateShadow()
        button.highlight(true)
        self.button = button
        installMonitors(actions)
    }

    func close() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors.removeAll()
        panel?.orderOut(nil)
        button?.highlight(false)
    }

    /// Closes first, then runs the action, so windows it moves or opens aren't covered by the panel.
    private func perform(_ action: @escaping () -> Void) {
        close()
        DispatchQueue.main.async(execute: action)
    }

    private func installMonitors(_ actions: LagoonMenuActions) {
        monitors.forEach(NSEvent.removeMonitor)
        monitors.removeAll()
        // Clicks in other apps close the menu. (Clicks on Cascade's own status item toggle it.)
        if let m = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown],
                                                     handler: { [weak self] _ in self?.close() }) {
            monitors.append(m)
        }
        if let m = NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: { [weak self] event in
            guard let self, self.isShown else { return event }
            if event.keyCode == 53 { self.close(); return nil }   // Esc
            if event.modifierFlags.contains(.command) {
                switch event.charactersIgnoringModifiers ?? "" {
                case ",": self.perform(actions.openSettings); return nil
                case "q": self.perform(actions.quit); return nil
                default: break
                }
            }
            return event
        }) {
            monitors.append(m)
        }
    }

    private func makePanel() -> NSPanel {
        let panel = MenuPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                              backing: .buffered, defer: true)
        panel.isFloatingPanel = true
        panel.level = .popUpMenu
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .utilityWindow
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        return panel
    }
}

/// Takes key focus (for Esc and ⌘ shortcuts) without activating Cascade.
private final class MenuPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

// MARK: - Content

struct LagoonMenuView: View {
    let state: LagoonMenuState
    let actions: LagoonMenuActions
    /// Closes the menu and runs the action.
    let perform: (@escaping () -> Void) -> Void

    private static let layouts: [(title: String, label: String, columns: Int, rows: Int)] = [
        ("1", "Single cascade", 1, 1), ("2", "2 columns", 2, 1), ("3", "3 columns", 3, 1),
        ("4", "4 columns", 4, 1), ("Auto", "Automatic columns", 0, 1), ("2×2", "2 × 2 grid", 2, 2),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if !state.trusted {
                MenuRow(title: "Grant Accessibility Access…", symbol: "exclamationmark.triangle.fill",
                        symbolColor: .orange) { perform(actions.grantAccess) }
                divider
            }
            MenuRow(title: "Cascade Visible Windows", symbol: "square.stack.3d.down.right",
                    shortcut: state.visibleShortcut) { perform(actions.cascadeVisible) }
            MenuRow(title: "Cascade All Windows", subtitle: "Including minimized and hidden",
                    symbol: "square.stack.3d.down.right.fill",
                    shortcut: state.allShortcut) { perform(actions.cascadeAll) }

            divider
            heading("Snap Focused Window To", trailing: state.snapHotkeys ? "⌃⌥1–9" : nil)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 5), spacing: 6) {
                ForEach(0..<max(state.groupCount, 1), id: \.self) { group in
                    MenuChip(title: "\(group + 1)", label: "Group \(group + 1)") { perform { actions.snap(group) } }
                }
                MenuChip(title: "Reset", label: "Reset Snapped Windows", symbol: "arrow.uturn.backward") {
                    perform(actions.resetSnaps)
                }
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 4)

            divider
            heading("Cascade Groups")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 6), spacing: 6) {
                ForEach(Self.layouts.indices, id: \.self) { i in
                    let layout = Self.layouts[i]
                    MenuChip(title: layout.title, label: layout.label,
                             selected: state.columns == layout.columns && state.rows == layout.rows) {
                        perform { actions.setLayout(layout.columns, layout.rows) }
                    }
                }
            }
            .padding(.horizontal, 8)
            HStack(spacing: 6) {
                MenuChip(title: "By application", label: "Group by Application",
                         selected: state.grouping == .application) { perform { actions.setGrouping(.application) } }
                MenuChip(title: "Manually", label: "Group Manually",
                         selected: state.grouping == .manual) { perform { actions.setGrouping(.manual) } }
            }
            .padding(.horizontal, 8)
            .padding(.top, 4)
            .padding(.bottom, 4)

            divider
            MenuRow(title: "Show Window Borders", symbol: "square.dashed", isOn: state.borders) {
                perform(actions.toggleBorders)
            }
            MenuRow(title: "Launch at Login", symbol: "power", isOn: state.launchAtLogin) {
                perform(actions.toggleLogin)
            }

            divider
            MenuRow(title: "Settings…", symbol: "gearshape", shortcut: "⌘,") { perform(actions.openSettings) }
            MenuRow(title: "About Cascade", symbol: "info.circle") { perform(actions.about) }
            MenuRow(title: "Quit Cascade", symbol: "xmark.circle", shortcut: "⌘Q") { perform(actions.quit) }
        }
        .padding(8)
        .frame(width: 300)
        .foregroundStyle(Color.lagoonText)
        .lagoonGlass(true)
        .padding(1)   // room for the glass edge
    }

    private var divider: some View {
        Rectangle()
            .fill(Color.lagoonTrack)
            .frame(height: 1)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .accessibilityHidden(true)
    }

    private func heading(_ title: String, trailing: String? = nil) -> some View {
        HStack {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(Color.lagoonInk)
            Spacer(minLength: 0)
            if let trailing { Text(trailing).font(.caption).foregroundStyle(.secondary) }
        }
        .padding(.horizontal, 10)
        .padding(.top, 2)
        .padding(.bottom, 6)
        .accessibilityAddTraits(.isHeader)
    }
}

/// A menu row: Lagoon icon, title, and a shortcut or an on/off switch; teal highlight on hover.
private struct MenuRow: View {
    let title: String
    var subtitle: String? = nil
    let symbol: String
    var symbolColor: Color = .lagoonInk
    var shortcut: String? = nil
    var isOn: Bool? = nil
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(symbolColor)
                    .frame(width: 22)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                    if let subtitle { Text(subtitle).font(.caption).foregroundStyle(.secondary) }
                }
                Spacer(minLength: 8)
                if let shortcut {
                    Text(shortcut).font(.callout).foregroundStyle(.secondary)
                }
                if let isOn {
                    Capsule()
                        .fill(isOn ? Color.lagoonAccent : Color.lagoonTrack)
                        .frame(width: 30, height: 18)
                        .overlay(alignment: isOn ? .trailing : .leading) {
                            Circle().fill(Color.white).padding(2)
                        }
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(hovering ? Color.lagoonAccentSoft : Color.clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityValue(isOn.map { $0 ? "On" : "Off" } ?? "")
    }
}

/// A capsule choice: teal when selected, highlighted on hover.
private struct MenuChip: View {
    let title: String
    /// Spoken by VoiceOver (e.g. "Group 3" for the chip "3").
    let label: String
    var symbol: String? = nil
    var selected = false
    let action: () -> Void
    @State private var hovering = false

    init(title: String, label: String, symbol: String? = nil, selected: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.label = label
        self.symbol = symbol
        self.selected = selected
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Group {
                if let symbol { Image(systemName: symbol) } else { Text(title).lineLimit(1) }
            }
            .font(.callout.weight(selected ? .semibold : .medium))
            .foregroundColor(selected ? Color.lagoonOnAccent : nil)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 28)
            .background(Capsule().fill(selected ? Color.lagoonAccent
                                       : hovering ? Color.lagoonAccentSoft : Color.lagoonTrack))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(label)
        .accessibilityLabel(label)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
