# Architecture

```
Sources/CascadeCore      layout and grouping logic: pure Swift, no AppKit
Sources/Cascade          the menu bar app: Accessibility, hot keys, drag-to-snap, window borders,
                         icons, the Lagoon appearance, SwiftUI settings
Sources/CascadeSelfTest  assertion checks for CascadeCore
```

## Code graph

Each box is a source file, with the types other files use most and its size. Orange tags mark
macOS frameworks that need special access. Generated from the source by `scripts/repo_report.py`.

<p align="center"><a href="code-graph.svg"><img src="code-graph.svg" alt="File-level dependency graph of the Cascade source code"></a></p>

## How a cascade runs

<p align="center"><a href="cascade-flow.svg"><img src="cascade-flow.svg" alt="Flow of a cascade: trigger, collect windows, plan, apply, raise"></a></p>

1. **Trigger**: a hot key, the menu, or a drop while drag-to-snap is active. `AppDelegate` passes
   the request to `Engine` with a snapshot of the settings. Requests that arrive while one is still
   running are dropped rather than queued.
2. **Collect**: `WindowSource` asks every regular app for its windows in parallel, in one batched
   Accessibility call per window, with a 0.75 s timeout so a hung app can't stall the cascade.
   Windows on other Spaces, full-screen windows, panels and dialogs are skipped. Front-to-back
   order comes from `CGWindowListCopyWindowInfo`.
3. **Plan**: `Planner` (in `CascadeCore`) assigns windows to groups, in this order: snapped
   windows, then manual app rules, then the remaining apps spread evenly. It then lays out the
   group regions and the cascade frames. Planning is pure, so it is covered by the self-tests.
4. **Apply**: `Engine` moves and resizes each window. Chrome and Electron apps' animation mode
   ("enhanced user interface") is switched off temporarily so the moves happen instantly.
5. **Raise**: windows are brought forward from back to front, one app at a time, and the window
   that was in front gets focus again.

Snapping uses the same pipeline, but only re-lays the groups whose contents changed.

## Window borders

`BorderController` keeps one click-through overlay window per display and paints every app
window's border in it, back to front, erasing behind each window so a border never shows over a
window in front of it. It refreshes on Accessibility window events, app and Space changes, 60 times
a second while something is dragged, and every 1.5 s as a safety net. Each app's color comes from
its icon (`IconColors`, sampled once per app) and is kept distinct from other apps in use
(`BorderPalette` in `CascadeCore`).

Refreshes are kept cheap: the display list is cached until the screens change, and app colors are
reused while the same apps stay in the same front-to-back order.

## Appearance: Classic and Lagoon

The **Design** setting (`CascadeSettings.appearance`) switches the whole app between the classic
look and **Lagoon**, the Lagoon Glass design language. Lagoon is built on Liquid Glass, so it needs
the macOS 26 SDK (Xcode 26) and macOS 26 at run time; `LagoonTheme.isSupported` checks both, and
elsewhere the option is hidden and a saved choice falls back to Classic.

- `CascadeCore/Lagoon.swift`: the design tokens (light and dark ground, glass, text, teal accent,
  16 pt corners, eight vivid palette colors) and `Lagoon.assignColors`, which gives each app the
  palette color nearest its icon, distinct between apps. Covered by the self-tests.
- `Cascade/LagoonTheme.swift`: AppKit and SwiftUI colors that follow light and dark mode, the
  `lagoonGlass` view modifier (`glassEffect`), and `LagoonTargetsView`, the snap overlay built
  from `NSGlassEffectView` panels.
- `Cascade/LagoonMenu.swift`: the menu bar menu in Lagoon. A system menu can't be restyled, so the
  status item opens a non-activating `NSPanel` with the same actions as the native menu (focus stays
  with the user's window, so snapping still targets it).
- `Cascade/SettingsView.swift`: `SettingsSection` (a Form section in Classic, a glass card in Lagoon),
  `ChoicePicker` (system picker or Lagoon segmented/radio control) and `LagoonSettingsStyle` (switch
  and button styles, accent and text colors) let one list of sections serve both looks.
- Each surface asks `LagoonTheme.isActive(settings)`: Settings (`SettingsView`), the menu bar menu
  (`AppDelegate.configureStatusItem`), the snap overlay
  (`SnapOverlay`), borders (`BorderController`), the menu bar icon (`MenuBarIcons`) and the app
  icon (`AppIconRenderer`).

Rendered menu bar and app icons are cached, since Settings redraws a dozen icon tiles whenever any
setting changes.

## Notes

- **Deep stacks**: when a stack is too tall for one diagonal, it continues in another pass that
  starts to the right of the previous one, so every window keeps a visible corner.
- **Private API**: `_AXUIElementGetWindow` maps an Accessibility window to its `CGWindowID`. It is
  also used by Rectangle and AltTab.
- **Global hot keys** use Carbon's `RegisterEventHotKey`, which needs no extra permission.
  Drag-to-snap watches mouse events only, never the keyboard.
