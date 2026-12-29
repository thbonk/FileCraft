## MODIFIED Requirements

### Requirement: Integration settings
The Integration pane SHALL offer: the terminal application for Open in Terminal (default Terminal); a "Use FileCraft as default file viewer" toggle (default off) that sets the system's file viewer preference, so that other applications' "Show in Finder" requests that honor it open in FileCraft; and removing items from the shelf after dragging them out (default off). Turning the toggle off SHALL make Finder the file viewer again. If the preference cannot be stored, the pane SHALL name the preferences file. The toggle SHALL NOT change which application opens folders, because macOS does not allow other applications to replace Finder as the default application for folders. The pane SHALL also offer "Quit Finder when FileCraft launches" (default off): while it is on, FileCraft quits Finder when it launches and opens Finder again when FileCraft quits; turning it on SHALL first warn that some system features, such as Time Machine, may not work correctly while Finder is not running. It SHALL offer "Hide Finder's desktop" (default off): FileCraft sets Finder's desktop preference and relaunches Finder, so that the desktop icons stay hidden even while FileCraft is not running; turning it off, Restore Defaults and Reset All Settings SHALL show the desktop again. And it SHALL offer "Use FileCraft desktop" (default off), which shows FileCraft's own desktop (see the desktop capability) in place of Finder's: while it is on, Finder's desktop SHALL be hidden as with "Hide Finder's desktop", that toggle SHALL show as on and SHALL be disabled, and a Desktop Options… button SHALL open the desktop options (the kinds of volumes shown, icon size, text size and label position). Turning "Use FileCraft desktop" off SHALL remove FileCraft's desktop and SHALL show Finder's desktop again unless "Hide Finder's desktop" was on before; Restore Defaults and Reset All Settings SHALL turn it off, show Finder's desktop again and reset the desktop options, and Reset All Settings SHALL also forget the remembered desktop positions. While the setting is on and FileCraft is not running, the desktop shows no icons.

#### Scenario: Become the default file viewer
- **WHEN** the user turns on "Use FileCraft as default file viewer" and another app that honors this preference reveals a file
- **THEN** FileCraft shows the file's folder with the file selected

#### Scenario: Folders opened by other applications
- **WHEN** the toggle is on and the user runs `open ~/Documents` in Terminal
- **THEN** Finder opens "~/Documents", because macOS keeps Finder as the application for folders

#### Scenario: Turn the toggle off
- **WHEN** the user turns the toggle off and another app that honors the file viewer preference reveals a file
- **THEN** Finder shows the file's folder with the file selected

#### Scenario: Quit Finder on launch
- **WHEN** "Quit Finder when FileCraft launches" is on and FileCraft launches
- **THEN** Finder is no longer running

#### Scenario: Finder returns when FileCraft quits
- **WHEN** "Quit Finder when FileCraft launches" is on and the user quits FileCraft
- **THEN** Finder runs again

#### Scenario: Hide Finder's desktop
- **WHEN** the user turns on "Hide Finder's desktop"
- **THEN** Finder relaunches and the desktop shows no icons

#### Scenario: Show Finder's desktop again
- **WHEN** the user turns "Hide Finder's desktop" off or clicks Restore Defaults in the Integration pane
- **THEN** Finder relaunches and the desktop shows its icons again

#### Scenario: Use FileCraft desktop
- **WHEN** the user turns on "Use FileCraft desktop"
- **THEN** Finder relaunches without its desktop icons, FileCraft's desktop shows the items of `~/Desktop` and the mounted disks, and "Hide Finder's desktop" shows as on and disabled

#### Scenario: Back to Finder's desktop
- **WHEN** "Hide Finder's desktop" was off, "Use FileCraft desktop" is on, and the user turns "Use FileCraft desktop" off
- **THEN** FileCraft's desktop disappears and Finder's desktop shows its icons again

#### Scenario: Finder's desktop stays hidden
- **WHEN** "Hide Finder's desktop" was on before the user turned "Use FileCraft desktop" on, and the user turns "Use FileCraft desktop" off
- **THEN** FileCraft's desktop disappears and the desktop shows no icons

#### Scenario: Restore Defaults removes FileCraft's desktop
- **WHEN** "Use FileCraft desktop" is on and the user clicks Restore Defaults in the Integration pane
- **THEN** FileCraft's desktop disappears, Finder's desktop shows its icons again, and the desktop options are reset
