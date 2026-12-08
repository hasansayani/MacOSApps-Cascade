# Changelog

## 3.0.0

### New
- **Lagoon appearance** (macOS 26 Tahoe and later): Settings → Design → *Lagoon* restyles Cascade
  in the Lagoon Glass design language, in light and dark mode:
  - Settings: aqua background, teal accent and a Liquid Glass layout preview.
  - Drag-to-snap: cascade groups appear as Liquid Glass panels; the drop target glows teal.
  - Window borders: eight vivid Lagoon colors, matched to each app's icon, with a glass rim.
  - Menu bar icon and app icon in Lagoon colors.
- **Menu bar icon colors**: *Bright*, *Dark*, *High contrast* and *Custom*, alongside
  *Multicolor*, *App icon* and *Monochrome*.

### Improved
- Window borders redraw with less work: the display list is cached and app colors are reused
  while the same apps stay in the same order.
- Settings no longer re-renders every icon tile, or re-reads the custom menu bar image from disk,
  each time a setting changes.
- Fixed a CPU loop while the Settings color picker was open; border follow-up refreshes are debounced.

### Privacy
- The app's install path is no longer written unredacted to the system log.
- The App Facts label names only the architecture and major macOS version of the measuring Mac.
- The About window's copyright reads "Cascade contributors".

## 2.2.0

Window borders in each app's icon color; menu bar icon designs (including a custom image) and app
icon themes; *Cascade All Windows* reliably restores minimized windows.

## 2.1.0

Windows stay on their own display when cascading; About Cascade in the menu; App Facts label;
binaries published as GitHub Releases.

## 2.0.1

Universal binary; fixed the Accessibility permission not being recognized after rebuilds.
