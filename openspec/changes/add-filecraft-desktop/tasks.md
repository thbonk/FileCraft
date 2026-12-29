## 1. Approval and settings

- [x] 1.1 Get the owner's approval for the AppKit touch points of design D2 and record it in the design's decision table
- [x] 1.2 Add `SettingsKeys` for "Use FileCraft desktop", the four volume kinds (internal, external, disk images on; servers off), desktop icon size, text size, label position and sort order, with tests for their defaults and for Restore Defaults and Reset All Settings
- [x] 1.3 Make `FinderReplacement` hide Finder's desktop while "Hide Finder's desktop" or "Use FileCraft desktop" is on, apply it at launch, and show Finder's desktop when "Use FileCraft desktop" turns off only if "Hide Finder's desktop" is off, with tests using the fake Finder controller and preference

## 2. Desktop models

- [x] 2.1 Add `Volume.isDiskImage` from DiskArbitration and `DesktopVolumeFilter` for the four kinds, with tests on volume fixtures
- [x] 2.2 Add `Location.desktop` (folder `~/Desktop`, display name "Desktop") and a `DirectoryListing` source that merges the Desktop folder's items with the filtered volumes and follows `DirectoryWatcher` and `VolumeMonitor`, volumes first in sidebar order, with tests that a new file and a mounted volume appear
- [x] 2.3 Implement `DesktopGrid` (cell size from icon and text size, top-right column order, next free cell, snap to the nearest free cell, overflow into the visible area, Sort By, Clean Up, 2-D arrow navigation), with tests including 1,000 items laid out within 50 ms
- [x] 2.4 Implement `DesktopLayoutStore` (versioned `DesktopLayout.json`, one table per resolution, keys from file identifier or volume UUID with name fallback, entries of missing items dropped after 30 days), with tests for rename, relaunch and resolution changes
- [x] 2.5 Introduce the `FileCommandContext` protocol for `FileCommandModel.window`, adopted by `BrowserWindowModel`, and run the existing `FileCommandTests` unchanged
- [x] 2.6 Implement `DesktopModel` (a `TabModel` at `.desktop` with the desktop options as icon view settings, folders opening in new windows, no navigation, its `FileCommandModel`, grid and layout store), with tests for New Folder, Paste and Move to Trash on the desktop
- [x] 2.7 Make Move to Trash and drops on the Trash eject ejectable volumes and leave other volumes untouched, with tests

## 3. Desktop window

- [x] 3.1 Add the `Window(id: "desktop")` scene at `.desktop` level with plain style, no restoration, removed commands and no external events, presented at launch only while the setting is on and never in the test host; extend `TestHostTests`
- [x] 3.2 Implement `DesktopWindowConfigurator` (Spaces and Mission Control behavior, excluded from the Window menu, transparent, frame on the main display's visible area, reapplied on screen parameter changes)
- [x] 3.3 Implement `DesktopView`: items placed by a custom `Layout` from `DesktopGrid`, icon view item views with readable labels on any wallpaper, selection by click, ⌘-click, ⇧-click, rectangle and ⌘A, type-select, arrow keys, Return to rename, Space for Quick Look, opening on double-click and ⌘↓
- [x] 3.4 Add the item and background context menus (New Folder, New Text File, Paste, Get Info, Sort By, Clean Up, Desktop Options…, Change Wallpaper…), Eject for volumes, and drag and drop with `DropPolicy`, drops on empty cells taking that cell
- [x] 3.5 Publish `.focusedSceneValue(\.desktop, model)` and let `BrowserCommands` act on the desktop for File and Edit commands; Go commands open a new browser window, except Go > Desktop, which keeps the desktop active; check with `MainMenuTests`
- [x] 3.6 Make the Dock icon's reopen and the Dock menu's New Window open a browser window when only the desktop is shown, and check that open requests from other applications still reach browser windows
- [x] 3.7 Add VoiceOver support (desktop announced as "Desktop", items with name and kind) and `#Preview` blocks with static fixtures in English and German, light and dark

## 4. Settings UI

- [x] 4.1 Add "Use FileCraft desktop" and Desktop Options… to the Integration pane, show "Hide Finder's desktop" as on and disabled while it is on, and open or dismiss the desktop window when the setting changes
- [x] 4.2 Add the `Window(id: "desktopOptions")` with the volume kinds, icon size, text size and label position, opened from the Integration pane and the desktop's background menu

## 5. Localization and verification

- [x] 5.1 Export localizations, add the German strings following `docs/dev/LOCALIZATION.md`, and run `LocalizationCoverageTests`
- [ ] 5.2 Run all tests, the Release build and the CI workflow
- [ ] 5.3 Check by hand: desktop over the wallpaper on every Space, Mission Control and Show Desktop, a mounted .dmg appearing and ejecting through ⌘⌫, positions after relaunch and after a resolution change, main display change, and Finder's desktop after turning the setting off
