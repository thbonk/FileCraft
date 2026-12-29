## Why

FileCraft can hide Finder's desktop and quit Finder, but then the desktop is empty: the files in `~/Desktop` and the mounted disks are no longer reachable there. Users who replace Finder with FileCraft want the desktop to keep working, with FileCraft's own commands, so that "Hide Finder's desktop" no longer means losing the desktop.

## What Changes

- New setting "Use FileCraft desktop" in the Integration pane (default off). Turning it on hides Finder's desktop, as "Hide Finder's desktop" does, and shows FileCraft's desktop instead; turning it off, Restore Defaults and Reset All Settings remove FileCraft's desktop and show Finder's desktop again.
- FileCraft's desktop is a window just above the wallpaper on the main display, on every Space, that Mission Control and Show Desktop leave in place.
- It shows every item in `~/Desktop` and the mounted volumes: internal and external disks, disk images, and optionally connected servers, chosen in the setting's options like Finder's "Show these items on the desktop".
- Items sit on a grid, starting at the top right; the user can drag them to other grid cells, and the positions are remembered. Sort By and Clean Up arrange them again.
- The desktop supports what a browser window's icon view does: selection by click, ⌘-click, ⇧-click and dragging a rectangle, type-to-select, opening, renaming, Quick Look, context menus, drag and drop in and out, and the File and Edit menu commands while the desktop is active. Folders open in a FileCraft browser window. Moving a volume to the Trash ejects it.
- The desktop follows changes on disk, volumes being mounted and unmounted, and changes of the main display and its resolution.
- **BREAKING** for the spec: the Integration requirement's sentence "FileCraft does not draw a desktop of its own" is replaced.

## Capabilities

### New Capabilities
- `desktop`: FileCraft's desktop window: what it shows, layout and remembered positions, interaction, commands, and how it follows the file system, volumes, displays and Spaces.

### Modified Capabilities
- `settings`: the Integration pane gains "Use FileCraft desktop" with its item options, and its relation to "Hide Finder's desktop", Restore Defaults and Reset All Settings.

## Impact

- New scene and views for the desktop (`Views/Desktop/`), a desktop model and a layout store for icon positions (`Stores/`).
- `Application/FileCraftApp.swift`: a desktop scene at the desktop window level; a small AppKit adjustment of the window's Spaces and Mission Control behavior, which SwiftUI does not offer.
- `Services/FinderReplacement.swift` and `SettingsKeys`: the new setting, applied at launch and quit.
- Reuses `TabModel`, `FileCommandModel`, `DirectoryListing`, `VolumeMonitor` and the icon view's item views; disk images need to be told apart from other volumes (`Volume`).
- Strings in `Localizable.xcstrings` with German translations; tests for the model, layout store and settings.
- The `settings` delta builds on `add-ui-specification`, which has not been archived yet; archive that change first.

## Non-goals

- A desktop on secondary displays; FileCraft's desktop uses the main display, as Finder does by default.
- Desktop stacks, widgets, and "Click wallpaper to reveal desktop", which belong to Finder and WindowServer.
- Changing the wallpaper; the desktop's context menu opens the Wallpaper settings instead.
- A desktop while FileCraft is not running; with the setting on, the desktop is empty then, as with "Hide Finder's desktop". Launching FileCraft at login is a separate change.
