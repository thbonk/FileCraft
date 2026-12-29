## Context

FileCraft is a SwiftUI app (macOS 27, Swift 6, default MainActor isolation) structured as in the design of `add-ui-specification`: browser windows own `BrowserWindowModel` → `PaneModel` → `TabModel`, which observes a `DirectoryListing`; menu commands reach the key window through `@FocusedValue(\.browserWindow)`; `FileCommandModel` runs the file commands on the window's active tab. `FinderReplacement` already hides Finder's desktop through Finder's `CreateDesktop` preference, and `SidebarSources`/`VolumeMonitor` keep the mounted volumes current. Its decision D9 lists the only allowed AppKit touch points; a desktop needs new ones.

The desktop must look and behave like Finder's: a window over the wallpaper, under every other window, on every Space, unaffected by Mission Control, showing `~/Desktop` and the mounted volumes with free but remembered positions.

## Goals / Non-Goals

**Goals:**
- Reuse the browser's item views, selection, commands, drag and drop and Quick Look instead of a second implementation.
- Keep desktop logic (grid, positions, which volumes show) in testable model types.
- Keep the AppKit surface to the window settings SwiftUI does not offer.

**Non-Goals:**
- Desktops on secondary displays, stacks, widgets, wallpaper changes, a desktop while FileCraft is not running (see the proposal).

## Decisions

### D1: A SwiftUI `Window` scene at the desktop window level

`Window("Desktop", id: "desktop")` with `.windowLevel(.desktop)`, `.windowStyle(.plain)`, a clear background, `.restorationBehavior(.disabled)`, `.commandsRemoved()` and `.handlesExternalEvents(matching: [])`, so that open requests from the Dock and other applications keep going to browser windows. `.defaultLaunchBehavior` presents it at launch only while "Use FileCraft desktop" is on and never in the test host; the Integration pane opens and dismisses it with `openWindow`/`dismissWindow` when the setting changes.

Alternative considered: an `NSPanel` with an `NSHostingView`, created by the app delegate. Rejected: it falls outside SwiftUI's scene graph, so focused values, `openWindow` and the environment would have to be bridged by hand.

### D2: AppKit window settings (extends D9)

Approved by the project owner on 2026-12-29: the `DesktopWindowConfigurator` and exactly the AppKit settings in the table below; anything else needs separate approval.

SwiftUI offers the window level but not Spaces and Mission Control behavior or a frame that follows the main display. A `DesktopWindowConfigurator`, a zero-size `NSViewRepresentable` in the desktop's background, reaches the hosting `NSWindow` in `viewDidMoveToWindow` and sets:

| Need | AppKit API |
|---|---|
| Every Space, stays in Mission Control and Show Desktop, not in ⌘` | `collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]` |
| Not in the Window menu | `isExcludedFromWindowsMenu = true` |
| Transparent, no shadow | `isOpaque = false`, `backgroundColor = .clear`, `hasShadow = false` |
| Covers the main display below the menu bar | `setFrame(_:display:)` with `NSScreen.screens.first?.visibleFrame`, again on `NSApplication.didChangeScreenParametersNotification` |

The main display is `NSScreen.screens.first`, not `NSScreen.main`, which follows the key window.

### D3: The desktop as a `Location` shown by a `TabModel`

A new `Location.desktop` case: `folderURL` is `~/Desktop`, so New Folder, Paste and the other folder commands work unchanged; its `DirectoryListing` merges the Desktop folder's items with the volumes `DesktopVolumeFilter` lets through, and follows both through `DirectoryWatcher` and `VolumeMonitor`. A `DesktopModel` owns that `TabModel` (icon view settings from the desktop options, `folderOpeningBehavior` fixed to new windows, navigation disabled) and a `FileCommandModel`.

`FileCommandModel.window` becomes a small protocol, `FileCommandContext` (`activeTab`, `otherPane`), which `BrowserWindowModel` and `DesktopModel` adopt; the desktop has no other pane. The desktop publishes `.focusedSceneValue(\.desktop, model)`. `BrowserCommands` resolves its target from `browserWindow ?? desktop` for the File and Edit commands; tab, pane, Go and View commands ignore the desktop, and Go commands with the desktop active open a new browser window, except Go > Desktop (⇧⌘D), which keeps the desktop active and does nothing else (decided by the project owner on 2026-12-29).

Alternative considered: a hidden `BrowserWindowModel` with one tab. Rejected: every tab, pane and navigation command would then need a guard against the desktop.

### D4: Grid layout as a pure model

`DesktopGrid` (value type) computes columns and rows from the visible size, the icon size and the text size, assigns cells right-to-left and top-to-bottom, snaps a drop point to the nearest free cell, finds the nearest free cell for items whose cells fall outside the visible area, and implements Sort By and Clean Up. The view places item views with a custom `Layout` from the grid's cells; it does not use `LazyVGrid`, whose cells cannot be left empty. Arrow keys move by cell (a 2-D variant of `GridNavigation`), and rubber-band selection reuses the icon view's hit testing.

### D5: Remembered positions

`DesktopLayoutStore`, a versioned `DesktopLayout.json` in Application Support like the other stores, keeps one table per display resolution ("1512x982") from item key to cell. Item keys survive renames and moves inside the Desktop folder: the file's `fileIdentifier` (stable inode on APFS) with the name as fallback, and the volume UUID (`volumeUUIDStringKey`) or, without one, the volume name. Cells of items that no longer exist are dropped after 30 days, so that a disk that is plugged in again returns to its cell. Reset All Settings deletes the file.

### D6: Kinds of volumes

`Volume` gains `isDiskImage`, read through DiskArbitration (`kDADiskDescriptionDeviceModelKey` is "Disk Image"), a system framework. `DesktopVolumeFilter` maps volumes to internal disk, external disk, disk image and connected server (`isLocal == false`) and filters by the desktop options.

### D7: Settings and Finder

New `SettingsKeys`: `usesFileCraftDesktop` (Integration), the four volume kinds, desktop icon size, text size, label position and sort order. `FinderReplacement` hides Finder's desktop while `hidesFinderDesktop || usesFileCraftDesktop` is true, applies it at launch, and when "Use FileCraft desktop" turns off shows Finder's desktop only if "Hide Finder's desktop" is off. Desktop Options… opens a `Window(id: "desktopOptions")`, from the Integration pane and from the desktop's background menu.

### D8: Behavior without browser windows

With the desktop shown, FileCraft always has a visible window. The app delegate's `applicationShouldHandleReopen` and the Dock menu's New Window therefore check for browser windows (`ActiveBrowserWindow` and `BrowserWindowModel.mostRecentlyActive`) instead of `hasVisibleWindows`, so that a click on the Dock icon still opens a browser window.

## Risks / Trade-offs

- [The desktop window steals focus from other apps when clicked] → Same as Finder's desktop; clicking the desktop activates FileCraft, which is expected.
- [SwiftUI resets window settings the configurator made, e.g. after a display change] → The configurator applies them again on `didChangeScreenParametersNotification` and on window key changes; a UI test checks level and collection behavior.
- [Many items on the desktop slow down layout] → `DesktopGrid` is O(n) per layout; a test lays out 1,000 items within 50 ms.
- [Open requests or ⌘N handled by the desktop scene] → `handlesExternalEvents(matching: [])` and D8; tests check that open requests still reach browser windows.
- [Mission Control, Stage Manager or a future macOS treats desktop-level windows differently] → The spec's scenarios are checked by hand on every macOS major version (verification list).

## Migration Plan

Additive and off by default. Users who have "Hide Finder's desktop" on keep it; turning "Use FileCraft desktop" on and off returns to that state. Rollback: turning the setting off removes the desktop and restores Finder's.

## Open Questions

None. Both earlier questions were decided by the project owner on 2026-12-29: the AppKit touch points of D2 are approved, and Go > Desktop with the desktop active keeps the desktop active (D3).
