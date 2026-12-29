/*
 * DesktopModel.swift
 * FileCraft
 *
 * Created by Thomas Bonk on 2026-12-29.
 * Copyright 2026 Thomas Bonk <thomas@meandmymac.de>
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *         http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

import CoreGraphics
import Foundation
import Observation

/// FileCraft's desktop: the items of `~/Desktop` and the mounted volumes on a grid, with the file commands of a
/// browser window.
///
/// The desktop shows a `TabModel` at `Location.desktop` in icon view. Folders open in new browser windows, and the
/// tab never navigates. Cells come from `DesktopGrid` and are remembered per resolution by `DesktopLayoutStore`.
@Observable
internal final class DesktopModel: FileCommandContext {

  // MARK: - Properties

  /// The desktop of the app, created when its window first appears.
  internal static let shared = DesktopModel()

  /// The tab whose items, selection and renaming the desktop shows.
  internal let tab: TabModel
  internal let fileCommands: FileCommandModel
  internal var infoWindowRequest: [FileReference] = []
  /// Increases when a browser window should open; the desktop's view opens it.
  internal private(set) var newWindowRequest = 0
  /// The grid for the visible area and the desktop options.
  internal private(set) var grid: DesktopGrid
  /// The cell of each item, by item ID.
  internal private(set) var cells: [FileItem.ID: DesktopCell] = [:]
  /// How the items are kept arranged; `none` leaves them where the user put them.
  internal private(set) var sortOrder: DesktopSortOrder

  @ObservationIgnored private let settings: SettingsStore
  @ObservationIgnored private let layoutStore: DesktopLayoutStore
  /// The layout store's key of each item, by item ID.
  @ObservationIgnored private var itemKeys: [FileItem.ID: String] = [:]
  /// The cells of items dropped on the desktop that are not listed yet, by comparable path.
  @ObservationIgnored private var pendingCells: [String: DesktopCell] = [:]

  internal var activeTab: TabModel {
    tab
  }

  internal var otherPane: PaneModel? {
    nil
  }

  /// The key of the remembered cells of the current visible area.
  internal var resolution: String {
    DesktopLayoutStore.resolutionKey(for: grid.size)
  }

  // MARK: - Initialization

  internal init(
    location: Location = .userDesktop,
    settings: SettingsStore = SettingsStore(),
    layoutStore: DesktopLayoutStore = .shared,
    listing: DirectoryListing = DirectoryListing(),
    fileCommands: FileCommandModel = FileCommandModel(),
    size: CGSize = CGSize(width: 1440, height: 900)
  ) {
    self.settings = settings
    self.layoutStore = layoutStore
    self.fileCommands = fileCommands
    sortOrder = settings.value(for: SettingsKeys.desktopSortOrder)
    tab = TabModel(location: location, viewSettings: Self.viewSettings(settings: settings), listing: listing)
    grid = Self.grid(size: size, settings: settings)
    tab.desktop = self
    // "Same tab" and "new tab" have no meaning on the desktop, so folders always open in a new window.
    tab.folderOpeningBehavior = { .newWindow }
    fileCommands.window = self
  }

  // MARK: - Loading

  /// Shows the Desktop folder and the volumes the desktop options choose, and keeps them current until the calling
  /// task is cancelled.
  internal func observe(sources: SidebarSources = .shared) async {
    guard let folder = tab.folderURL else {
      return
    }
    await layoutStore.loadIfNeeded()
    let volumes = sources.volumeUpdates(filter: DesktopVolumeFilter(settings: settings))
    await tab.listing.observeDesktop(
      folder, includingHiddenItems: settings.value(for: SettingsKeys.showsHiddenFiles), volumes: volumes)
  }

  // MARK: - FileCommandContext

  internal func requestNewWindow(showing location: Location) {
    NewWindowQueue.push(location)
    newWindowRequest += 1
  }

  // MARK: - Options and Size

  /// Applies changed desktop options: icon size, text size and label position change the grid.
  internal func applyOptions() async {
    tab.viewSettings = Self.viewSettings(settings: settings)
    sortOrder = settings.value(for: SettingsKeys.desktopSortOrder)
    grid = Self.grid(size: grid.size, settings: settings)
    await relayout()
  }

  /// Lays the items out for a new visible area, using the cells remembered for that resolution.
  internal func setVisibleSize(_ size: CGSize) async {
    guard size != grid.size, size.width > 0, size.height > 0 else {
      return
    }
    grid = Self.grid(size: size, settings: settings)
    await relayout()
  }

  // MARK: - Layout

  /// Assigns cells to the listed items: remembered cells, cells of dropped items, then the next free cells; with a
  /// sort order, all items in that order. Cells of new items are remembered, cells of items moved inside a smaller
  /// area are not.
  internal func relayout() async {
    let items = tab.visibleItems
    let volumes = tab.listing.desktopVolumes
    let fileURLs = items.filter { volumes[$0.id] == nil }.map(\.url)
    let fileKeys = await DesktopItemKey.keys(forFilesAt: fileURLs)
    var keys: [FileItem.ID: String] = [:]
    for item in items {
      keys[item.id] = volumes[item.id].map(DesktopItemKey.key(for:)) ?? fileKeys[item.url]
    }
    itemKeys = keys
    let itemsInOrder = orderedItems(items, volumes: volumes)
    let ordered = itemsInOrder.map(\.id)

    let newCells: [FileItem.ID: DesktopCell]
    var cellsToRemember: [FileItem.ID: DesktopCell] = [:]
    if sortOrder == .none {
      let stored = layoutStore.cells(for: resolution)
      var remembered: [FileItem.ID: DesktopCell] = [:]
      for item in itemsInOrder {
        if let cell = pendingCells.removeValue(forKey: item.url.comparablePath) {
          remembered[item.id] = cell
          cellsToRemember[item.id] = cell
        } else if let key = keys[item.id], let cell = stored[key] {
          remembered[item.id] = cell
        }
      }
      newCells = grid.layout(ordered, remembered: remembered)
      for id in ordered where remembered[id] == nil {
        cellsToRemember[id] = newCells[id]
      }
    } else {
      pendingCells = [:]
      newCells = grid.arranged(ordered)
      cellsToRemember = newCells
    }
    cells = newCells
    remember(cellsToRemember)
  }

  /// Moves `ids`, dragged on the desktop, so that the first lands in the free cell nearest to `point` and the others
  /// in the free cells nearest to it. Moving items ends the sort order.
  internal func move(_ ids: [FileItem.ID], to point: CGPoint) {
    var occupied = Set(cells.filter { ids.contains($0.key) == false }.values)
    var anchor = point
    var moved: [FileItem.ID: DesktopCell] = [:]
    for id in ids where cells[id] != nil {
      let cell = grid.snap(anchor, occupied: occupied)
      occupied.insert(cell)
      moved[id] = cell
      let frame = grid.frame(of: cell)
      anchor = CGPoint(x: frame.midX, y: frame.midY)
    }
    guard moved.isEmpty == false else {
      return
    }
    setSortOrder(.none)
    cells.merge(moved) { _, new in new }
    remember(cells)
  }

  /// Puts items that are about to appear, such as files dropped from a browser window, into the free cell nearest
  /// to `point` once they are listed.
  internal func place(_ urls: [URL], at point: CGPoint) {
    var occupied = Set(cells.values).union(pendingCells.values)
    var anchor = point
    for url in urls {
      guard let folder = tab.folderURL else {
        return
      }
      let cell = grid.snap(anchor, occupied: occupied)
      occupied.insert(cell)
      pendingCells[folder.appending(path: url.lastPathComponent).comparablePath] = cell
      let frame = grid.frame(of: cell)
      anchor = CGPoint(x: frame.midX, y: frame.midY)
    }
  }

  /// Sort By: keeps the items arranged in `order` from the top right; `none` keeps the current cells.
  internal func sort(by order: DesktopSortOrder) async {
    setSortOrder(order)
    if order == .none {
      remember(cells)
    } else {
      await relayout()
    }
  }

  /// Clean Up: closes the gaps between items without changing their order.
  internal func cleanUp() {
    setSortOrder(.none)
    cells = grid.cleanedUp(cells)
    remember(cells)
  }

  // MARK: - Selection

  /// Moves the selection to the nearest item in `direction`, or selects the first item when nothing is selected.
  internal func moveSelection(_ direction: GridNavigation.Direction) {
    let selected = tab.selectedItems.last.flatMap { cells[$0.id] }
    guard let selected else {
      if let first = cells.min(by: { grid.fillIndex(of: $0.value) < grid.fillIndex(of: $1.value) }) {
        tab.select(first.key)
      }
      return
    }
    if let id = grid.neighbor(of: selected, moving: direction, in: cells) {
      tab.select(id)
    }
  }

  /// The item IDs in fill order, as type-select, ⇧-click and VoiceOver go through them.
  internal var itemOrder: [FileItem.ID] {
    cells.sorted { grid.fillIndex(of: $0.value) < grid.fillIndex(of: $1.value) }.map(\.key)
  }

  // MARK: - Private

  /// The items in the order they take free cells: volumes first, in the sidebar's order, then the Desktop folder's
  /// items in listing order or in the sort order.
  private func orderedItems(_ items: [FileItem], volumes: [FileItem.ID: Volume]) -> [FileItem] {
    let volumeItems = items.filter { volumes[$0.id] != nil }
    let fileItems = items.filter { volumes[$0.id] == nil }
    guard let key = sortOrder.sortKey else {
      return volumeItems + fileItems
    }
    let sorting = ItemSorting(order: ItemSortOrder(key: key, isAscending: true, foldersFirst: false))
    return volumeItems + sorting.sorted(fileItems)
  }

  private func setSortOrder(_ order: DesktopSortOrder) {
    sortOrder = order
    settings.set(order, for: SettingsKeys.desktopSortOrder)
  }

  private func remember(_ cells: [FileItem.ID: DesktopCell]) {
    var byKey: [String: DesktopCell] = [:]
    for (id, cell) in cells where grid.contains(cell) {
      if let key = itemKeys[id] {
        byKey[key] = cell
      }
    }
    layoutStore.update(byKey, presentKeys: Set(itemKeys.values), for: resolution)
  }

  private static func viewSettings(settings: SettingsStore) -> ViewSettings {
    var viewSettings = ViewSettings()
    viewSettings.viewMode = .icons
    viewSettings.iconSize = settings.value(for: SettingsKeys.desktopIconSize)
    viewSettings.textSize = settings.value(for: SettingsKeys.desktopTextSize)
    viewSettings.labelPosition = settings.value(for: SettingsKeys.desktopLabelPosition)
    viewSettings.showsIconPreviews = settings.value(for: SettingsKeys.showsIconPreviews)
    return viewSettings
  }

  private static func grid(size: CGSize, settings: SettingsStore) -> DesktopGrid {
    DesktopGrid(
      size: size,
      iconSize: settings.value(for: SettingsKeys.desktopIconSize),
      textSize: settings.value(for: SettingsKeys.desktopTextSize),
      labelPosition: settings.value(for: SettingsKeys.desktopLabelPosition))
  }
}

extension DesktopSortOrder {
  /// The sort key of the order, or nil for `none`.
  nonisolated internal var sortKey: SortKey? {
    switch self {
    case .none:
      nil
    case .name:
      .name
    case .kind:
      .kind
    case .dateModified:
      .dateModified
    case .dateAdded:
      .dateAdded
    case .size:
      .size
    case .tags:
      .tags
    }
  }
}
