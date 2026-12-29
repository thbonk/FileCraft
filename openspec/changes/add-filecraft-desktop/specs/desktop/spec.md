## ADDED Requirements

### Requirement: Desktop window
While "Use FileCraft desktop" is on and FileCraft runs, FileCraft SHALL show its desktop: a borderless, transparent window that covers the main display below the menu bar, at the desktop window level, so that the wallpaper shows through it and every other window lies above it. The window SHALL appear on every Space, SHALL stay in place in Mission Control and when the user shows the desktop, SHALL NOT appear in the Window menu, in ⌘` window cycling or as a window that FileCraft restores at relaunch, and SHALL NOT count as an open browser window, so that FileCraft's behavior without browser windows stays the same. When the setting is off, FileCraft SHALL show no desktop window.

#### Scenario: Desktop above the wallpaper
- **WHEN** "Use FileCraft desktop" is on and FileCraft launches
- **THEN** the desktop shows its items on the main display over the wallpaper, behind all windows

#### Scenario: Every Space
- **WHEN** the user switches to another Space
- **THEN** the desktop shows the same items there

#### Scenario: Show Desktop
- **WHEN** the user shows the desktop with Mission Control's gesture or key
- **THEN** the windows move aside and the desktop stays visible and usable

#### Scenario: Not a browser window
- **WHEN** the desktop is shown and the user closes the last browser window
- **THEN** FileCraft behaves as without browser windows, and the Window menu does not list the desktop

### Requirement: Desktop items
The desktop SHALL show every item in the user's Desktop folder (`~/Desktop`), with hidden items only while Show Hidden Files is on, and the mounted volumes of the kinds chosen in the desktop options: internal disks, external disks, disk images, and connected servers. By default the desktop SHALL show internal disks, external disks and disk images, and SHALL NOT show connected servers. Volumes SHALL come first, in the order of the sidebar's Locations, followed by the Desktop folder's items. Items SHALL use the icon, name and Finder tags shown in icon view; a disk image's volume SHALL show its own icon.

#### Scenario: Files on the desktop
- **WHEN** `~/Desktop` contains "Notes.txt" and the folder "Projects"
- **THEN** the desktop shows both with their icons and names

#### Scenario: Mounted disk image
- **WHEN** the user opens a .dmg file and its volume mounts
- **THEN** the volume appears on the desktop within two seconds

#### Scenario: Unmounted volume
- **WHEN** a volume shown on the desktop is ejected or unplugged
- **THEN** it disappears from the desktop within two seconds

#### Scenario: Connected servers hidden by default
- **WHEN** a network share is mounted and the desktop options are unchanged
- **THEN** the desktop does not show the share

#### Scenario: Changes in the Desktop folder
- **WHEN** another application creates, renames or deletes an item in `~/Desktop`
- **THEN** the desktop shows the change within two seconds

### Requirement: Desktop layout
The desktop SHALL place items on a grid whose cell size follows the desktop's icon size and text size, filling columns from the top right corner downward and then leftward. New items SHALL take the next free cell. The user SHALL be able to drag items to other cells; a dropped item SHALL snap to the nearest free cell. FileCraft SHALL remember each item's cell per display resolution, also across relaunches, and SHALL keep the cells of items that are renamed or moved within the Desktop folder. When the visible area shrinks so that cells fall outside it, the affected items SHALL move to the nearest free cells inside without changing the remembered cells for the larger area. The desktop's context menu SHALL offer Sort By (none, name, kind, date modified, date added, size, tags), which keeps the items arranged in that order, and Clean Up, which moves items to the nearest free cells without changing their order. Icon size, text size and label position SHALL be set in the desktop options.

#### Scenario: Remembered position
- **WHEN** the user drags "Notes.txt" to the bottom left cell and relaunches FileCraft
- **THEN** "Notes.txt" is in the bottom left cell

#### Scenario: Renamed item keeps its cell
- **WHEN** the user renames "Notes.txt" to "Ideas.txt"
- **THEN** "Ideas.txt" is in the cell "Notes.txt" was in

#### Scenario: Sort by name
- **WHEN** the user chooses Sort By > Name
- **THEN** the items fill the grid from the top right in name order, and items added later take their place in that order

#### Scenario: Smaller resolution
- **WHEN** the display's resolution decreases so that some cells are no longer visible
- **THEN** the items of those cells move to free cells inside the visible area, and they return to their cells when the resolution is restored

### Requirement: Desktop selection and opening
The desktop SHALL support selection as icon view does: click, ⌘-click, ⇧-click, dragging a selection rectangle from an empty area, ⌘A, type-to-select, and the arrow keys moving between grid cells. A click in an empty area SHALL deselect all items. Double-click or ⌘↓ SHALL open items: folders and volumes open in a FileCraft browser window, following the setting for where folders open with "same tab" meaning a new window, and other items open in their default applications. Return SHALL start renaming the selected item, and Space SHALL show Quick Look for the selection.

#### Scenario: Open a folder
- **WHEN** the user double-clicks the folder "Projects" on the desktop
- **THEN** a FileCraft browser window shows "~/Desktop/Projects" and becomes active

#### Scenario: Open a volume
- **WHEN** the user double-clicks a disk image's volume on the desktop
- **THEN** a FileCraft browser window shows the volume's root folder

#### Scenario: Rectangle selection
- **WHEN** the user drags a rectangle across three items from an empty area
- **THEN** the three items are selected

#### Scenario: Deselect
- **WHEN** items are selected and the user clicks an empty area of the desktop
- **THEN** no item is selected

### Requirement: Desktop commands
While the desktop is the active window, the File and Edit menu commands that act on a browser window's selection or current folder SHALL act on the desktop's selection and on `~/Desktop`: among them New Folder, New Folder with Selection, New Text File, Open, Get Info, Rename, Duplicate, Make Alias, Compress, Move to Trash, Copy, Cut, Paste, Select All and Undo. The desktop SHALL offer the item context menu of icon view for selected items and a background menu with New Folder, New Text File, Paste, Get Info for the Desktop folder, Sort By, Clean Up, Desktop Options… and Change Wallpaper…, which opens the Wallpaper pane of System Settings. Volumes SHALL offer Eject. Move to Trash, ⌘⌫ or dragging a volume to the Trash in the Dock SHALL eject an ejectable volume, and SHALL leave volumes that cannot be ejected, such as the startup disk, where they are, without an error.

#### Scenario: New Folder on the desktop
- **WHEN** the desktop is active and the user presses ⇧⌘N
- **THEN** "untitled folder" appears in `~/Desktop` and on the desktop, selected and with its name being edited

#### Scenario: Move to Trash on a disk image
- **WHEN** the user selects a disk image's volume on the desktop and presses ⌘⌫
- **THEN** the volume is ejected and disappears from the desktop

#### Scenario: Startup disk stays
- **WHEN** the user selects the startup disk and presses ⌘⌫
- **THEN** nothing happens to the startup disk

#### Scenario: Change Wallpaper
- **WHEN** the user chooses Change Wallpaper… in the desktop's background menu
- **THEN** System Settings opens the Wallpaper pane

### Requirement: Desktop drag and drop
The desktop SHALL accept and start drags as browser windows do, with the same rules for moving, copying and making aliases (DropPolicy). Items dropped on an empty cell SHALL go into `~/Desktop` and take the cell they were dropped on; items dropped on a folder or volume SHALL go into it. Items dragged from the desktop to a browser window, another application or the Trash SHALL behave as from a browser window; a dragged volume SHALL not be moved or copied, except that dropping it on the Trash ejects it.

#### Scenario: Drop a file from a browser window
- **WHEN** the user drags "Report.pdf" from a browser window showing another folder on the same volume to an empty desktop cell
- **THEN** "Report.pdf" moves to `~/Desktop` and appears in that cell

#### Scenario: Drop onto a volume
- **WHEN** the user drags a file from the desktop onto an external disk shown on the desktop
- **THEN** the file is copied to the disk's root folder

### Requirement: Desktop and displays
The desktop SHALL follow the main display: when the user changes the main display, its resolution or the arrangement of displays, or the menu bar or Dock changes the visible area, the desktop SHALL move and resize to the new main display and lay its items out again within two seconds, using the cells remembered for that resolution. Secondary displays SHALL show no FileCraft desktop.

#### Scenario: Main display changes
- **WHEN** the user makes another display the main display
- **THEN** the desktop moves to that display and shows its items there

### Requirement: Desktop accessibility and appearance
The desktop SHALL support VoiceOver like icon view, with the desktop announced as "Desktop" and each item with its name and kind, SHALL show selected items with the system's selection appearance in light and dark mode, SHALL keep item names readable on any wallpaper with a text shadow or a selection background, and SHALL scale item names with the desktop's text size setting.

#### Scenario: VoiceOver
- **WHEN** VoiceOver moves to an item on the desktop
- **THEN** VoiceOver speaks the item's name and kind, and the desktop is announced as "Desktop"
