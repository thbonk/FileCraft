/*
 * DesktopView.swift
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

import AppKit
import SwiftUI

/// FileCraft's desktop: the items of `~/Desktop` and the mounted volumes on a grid over the wallpaper, with icon view's
/// selection, opening, renaming, Quick Look, context menus and drag and drop.
internal struct DesktopView: View {

  // MARK: - Properties

  /// The ID of the desktop's window.
  internal static let windowID = "desktop"
  /// The ID of the desktop options' window.
  internal static let optionsWindowID = "desktopOptions"

  internal let model: DesktopModel

  @AppStorage(SettingsKeys.alwaysShowsFileExtensions.name)
  private var alwaysShowsExtensions = SettingsKeys.alwaysShowsFileExtensions.defaultValue
  @AppStorage(SettingsKeys.returnKeyAction.name) private var returnKeyAction = SettingsKeys.returnKeyAction.defaultValue
  @AppStorage(SettingsKeys.sizeUnits.name) private var sizeUnits = SettingsKeys.sizeUnits.defaultValue
  @AppStorage(SettingsKeys.showsHiddenFiles.name) private var showsHiddenFiles = SettingsKeys.showsHiddenFiles.defaultValue
  @AppStorage(SettingsKeys.desktopShowsInternalDisks.name)
  private var showsInternalDisks = SettingsKeys.desktopShowsInternalDisks.defaultValue
  @AppStorage(SettingsKeys.desktopShowsExternalDisks.name)
  private var showsExternalDisks = SettingsKeys.desktopShowsExternalDisks.defaultValue
  @AppStorage(SettingsKeys.desktopShowsDiskImages.name)
  private var showsDiskImages = SettingsKeys.desktopShowsDiskImages.defaultValue
  @AppStorage(SettingsKeys.desktopShowsServers.name) private var showsServers = SettingsKeys.desktopShowsServers.defaultValue
  @AppStorage(SettingsKeys.desktopIconSize.name) private var iconSize = SettingsKeys.desktopIconSize.defaultValue
  @AppStorage(SettingsKeys.desktopTextSize.name) private var textSize = SettingsKeys.desktopTextSize.defaultValue
  @AppStorage(SettingsKeys.desktopLabelPosition.name) private var labelPosition = SettingsKeys.desktopLabelPosition.defaultValue
  @AppStorage(SettingsKeys.desktopSortOrder.name) private var sortOrder = SettingsKeys.desktopSortOrder.defaultValue
  @Environment(\.locale) private var locale
  @AppStorage(SettingsKeys.usesFileCraftDesktop.name)
  private var usesFileCraftDesktop = SettingsKeys.usesFileCraftDesktop.defaultValue
  @Environment(\.openWindow) private var openWindow
  @Environment(\.dismissWindow) private var dismissWindow
  @State private var size: CGSize = .zero
  @State private var rubberBand: CGRect?
  @State private var selectionBeforeRubberBand: Set<FileItem.ID> = []
  @FocusState private var isFocused: Bool

  nonisolated private static let coordinateSpaceName = "desktop"

  private var tab: TabModel {
    model.tab
  }

  // MARK: - Body

  internal var body: some View {
    let items = itemsInOrder
    let cellWidth = model.grid.cellSize.width - 8
    ZStack(alignment: .topLeading) {
      background(items: items)
      DesktopGridLayout(grid: model.grid) {
        ForEach(items) { item in
          cell(for: item, width: cellWidth, order: items)
            .frame(width: model.grid.cellSize.width, height: model.grid.cellSize.height, alignment: .top)
            .layoutValue(key: DesktopCellKey.self, value: model.cells[item.id])
        }
      }
      rubberBandOverlay
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .fileDragContainer(tab: tab, items: items)
    .coordinateSpace(.named(Self.coordinateSpaceName))
    .onGeometryChange(for: CGSize.self) { geometry in
      geometry.size
    } action: { newSize in
      size = newSize
    }
    .modifier(FileViewSupport(tab: tab))
    .modifier(FileCommandAlerts(commands: model.fileCommands))
    .focusable()
    .focused($isFocused)
    .focusEffectDisabled()
    .onKeyPress(phases: [.down, .repeat]) { press in
      handle(press, items: items)
    }
    .focusedSceneValue(\.desktop, model)
    .accessibilityElement(children: .contain)
    .accessibilityLabel(Text("Desktop"))
    .task(id: VolumeOptions(
      internalDisks: showsInternalDisks, externalDisks: showsExternalDisks, diskImages: showsDiskImages,
      servers: showsServers, hiddenFiles: showsHiddenFiles)
    ) {
      await model.observe()
    }
    .task(id: LayoutOptions(iconSize: iconSize, textSize: textSize, labelPosition: labelPosition, sortOrder: sortOrder)) {
      await model.applyOptions()
    }
    .task(id: size) {
      await model.setVisibleSize(size)
    }
    .task(id: tab.listing.itemsRevision) {
      await model.relayout()
    }
    .onChange(of: model.newWindowRequest) {
      openWindow(id: "browser")
    }
    .onChange(of: model.infoWindowRequest) { _, references in
      for reference in references.prefix(BrowserWindowModel.infoWindowLimit) {
        openWindow(id: InfoWindowView.windowID, value: reference)
      }
      if references.isEmpty == false {
        model.infoWindowRequest = []
      }
    }
    .onChange(of: tab.focusRequest) {
      isFocused = true
    }
    .onChange(of: usesFileCraftDesktop) { _, usesDesktop in
      // Turning the setting off, also through Restore Defaults or Reset All Settings, closes the desktop.
      if usesDesktop == false {
        dismissWindow(id: Self.windowID)
      }
    }
    .onAppear {
      // The Dock icon and the Dock menu's New Window open browser windows through it, also when only the desktop is
      // shown.
      AppDelegate.openBrowserWindow = { [openWindow] in
        openWindow(id: "browser")
      }
    }
  }

  // MARK: - Items

  /// The items in fill order, the order of type-select, ⇧-click and VoiceOver.
  private var itemsInOrder: [FileItem] {
    let byID = Dictionary(tab.visibleItems.map { ($0.id, $0) }) { first, _ in first }
    return model.itemOrder.compactMap { byID[$0] }
  }

  private func cell(for item: FileItem, width: CGFloat, order: [FileItem]) -> some View {
    IconCell(
      item: item,
      name: ItemPresentation.displayName(of: item, alwaysShowsExtensions: alwaysShowsExtensions),
      settings: tab.viewSettings,
      width: width,
      isSelected: tab.selection.contains(item.id),
      isRenaming: tab.renamingItemID == item.id,
      tab: tab,
      sizeUnits: sizeUnits,
      locale: locale,
      labelStyle: .desktop)
    .onTapGesture {
      click(item, order: order)
    }
    .simultaneousGesture(
      TapGesture(count: 2).onEnded {
        tab.open(item)
      })
    .contextMenu {
      FileItemContextMenu(items: tab.selection.contains(item.id) ? tab.selectedItems : [item], tab: tab)
    }
    .draggable(containerItemID: item.id)
    // Folders and volumes take drops; they open in a browser window, so they do not spring open on the desktop.
    .fileDropTarget(tab.opensAsFolder(item) ? item.url : nil, tab: tab)
  }

  // MARK: - Background

  private func background(items: [FileItem]) -> some View {
    Color.clear
      .contentShape(Rectangle())
      .onTapGesture {
        isFocused = true
        if NSEvent.modifierFlags.isDisjoint(with: [.command, .shift]) {
          tab.deselectAll()
        }
      }
      .gesture(rubberBandGesture)
      .contextMenu {
        DesktopBackgroundMenu(model: model)
      }
      .dropDestination(for: URL.self) { urls, session in
        drop(
          urls, at: session.location, keys: DropKeys(suggested: session.suggestedOperations),
          draggedIDs: session.localSession?.draggedItemIDs(for: FileItem.ID.self) ?? [])
      }
      .dropConfiguration { session in
        DropConfiguration(operation: operation(for: session))
      }
  }

  /// Items from the desktop itself move to the cells they are dropped on; other items go into the Desktop folder and
  /// take the cell they were dropped on. Volumes are never copied or moved.
  private func drop(_ urls: [URL], at point: CGPoint, keys: DropKeys, draggedIDs: [FileItem.ID]) {
    let desktopIDs = Set(model.cells.keys)
    let isFromDesktop = draggedIDs.isEmpty == false && draggedIDs.allSatisfy(desktopIDs.contains)
    let includesVolume = draggedIDs.contains { tab.listing.desktopVolumes[$0] != nil }
    if isFromDesktop, keys == .none || keys == .move || includesVolume {
      model.move(draggedIDs, to: point)
      return
    }
    guard let folder = tab.folderURL, includesVolume == false else {
      return
    }
    model.place(urls, at: point)
    let commands = model.fileCommands
    Task { await commands.drop(urls, into: folder, keys: keys) }
  }

  private func operation(for session: DropSession) -> DropOperation {
    let keys = DropKeys(suggested: session.suggestedOperations)
    let ids = session.localSession?.draggedItemIDs(for: FileItem.ID.self) ?? []
    let desktopIDs = Set(model.cells.keys)
    if ids.isEmpty == false, ids.allSatisfy(desktopIDs.contains) {
      return keys == .copy ? .copy : (keys == .alias ? .alias : .move)
    }
    guard let folder = tab.folderURL, ids.isEmpty == false else {
      return keys == .alias ? .alias : (keys == .move ? .move : .copy)
    }
    switch DropPolicy().action(for: ids.map { URL(filePath: $0) }, into: folder, keys: keys) {
    case .move:
      return .move
    case .copy:
      return .copy
    case .alias:
      return .alias
    case .nothing, .refuse:
      return .forbidden
    }
  }

  // MARK: - Selection

  private func click(_ item: FileItem, order: [FileItem]) {
    isFocused = true
    let modifiers = NSEvent.modifierFlags
    if modifiers.contains(.command) {
      tab.toggleSelection(item.id)
    } else if modifiers.contains(.shift) {
      tab.extendSelection(to: item.id, in: order.map(\.id))
    } else {
      tab.select(item.id)
    }
  }

  /// Selects the items whose cells intersect the dragged rectangle; with ⌘ or ⇧ in addition to the selection.
  private var rubberBandGesture: some Gesture {
    DragGesture(minimumDistance: 4, coordinateSpace: .named(Self.coordinateSpaceName))
      .onChanged { value in
        if rubberBand == nil {
          selectionBeforeRubberBand = NSEvent.modifierFlags.isDisjoint(with: [.command, .shift]) ? [] : tab.selection
          isFocused = true
        }
        let rect = CGRect(
          x: min(value.startLocation.x, value.location.x),
          y: min(value.startLocation.y, value.location.y),
          width: abs(value.location.x - value.startLocation.x),
          height: abs(value.location.y - value.startLocation.y))
        rubberBand = rect
        let hits = model.cells.compactMap { rect.intersects(model.grid.frame(of: $0.value)) ? $0.key : nil }
        tab.selection = selectionBeforeRubberBand.union(hits)
      }
      .onEnded { _ in
        rubberBand = nil
      }
  }

  @ViewBuilder
  private var rubberBandOverlay: some View {
    if let rubberBand {
      Rectangle()
        .fill(Color.white.opacity(0.15))
        .overlay {
          Rectangle().strokeBorder(Color.white.opacity(0.8), lineWidth: 1)
        }
        .frame(width: rubberBand.width, height: rubberBand.height)
        .offset(x: rubberBand.minX, y: rubberBand.minY)
        .allowsHitTesting(false)
    }
  }

  // MARK: - Keyboard

  private func handle(_ press: KeyPress, items: [FileItem]) -> KeyPress.Result {
    if let direction = Self.direction(for: press.key), press.modifiers.isDisjoint(with: [.command, .option, .control, .shift]) {
      guard tab.renamingItemID == nil else {
        return .ignored
      }
      model.moveSelection(direction)
      return .handled
    }
    guard press.phase == .down else {
      return .ignored
    }
    if press.key == "a", press.modifiers == .command, tab.renamingItemID == nil {
      tab.selectAll()
      return .handled
    }
    return FileKeyHandler(tab: tab, returnKeyAction: returnKeyAction, alwaysShowsExtensions: alwaysShowsExtensions, locale: locale)
      .handle(press, items: items)
  }

  private static func direction(for key: KeyEquivalent) -> GridNavigation.Direction? {
    switch key {
    case .leftArrow:
      .left
    case .rightArrow:
      .right
    case .upArrow:
      .up
    case .downArrow:
      .down
    default:
      nil
    }
  }
}

// MARK: - Task IDs

/// The options that decide which items the desktop lists.
private struct VolumeOptions: Hashable {
  let internalDisks: Bool
  let externalDisks: Bool
  let diskImages: Bool
  let servers: Bool
  let hiddenFiles: Bool
}

/// The options that decide where and how the desktop places its items.
private struct LayoutOptions: Hashable {
  let iconSize: Double
  let textSize: BrowserTextSize
  let labelPosition: LabelPosition
  let sortOrder: DesktopSortOrder
}

// MARK: - Layout

/// The cell a desktop item is placed in.
nonisolated private struct DesktopCellKey: LayoutValueKey {
  static let defaultValue: DesktopCell? = nil
}

/// Places each subview in the frame of its `DesktopCellKey` cell. Unlike a lazy grid it leaves cells empty, so that
/// items stay where the user put them.
private struct DesktopGridLayout: Layout {

  let grid: DesktopGrid

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    proposal.replacingUnspecifiedDimensions()
  }

  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    for subview in subviews {
      guard let cell = subview[DesktopCellKey.self] else {
        // Items appear once the model assigned a cell, after the next layout pass.
        subview.place(at: CGPoint(x: bounds.minX, y: bounds.maxY + 10_000), proposal: .zero)
        continue
      }
      let frame = grid.frame(of: cell)
      subview.place(
        at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
        anchor: .topLeading,
        proposal: ProposedViewSize(frame.size))
    }
  }
}

// MARK: - Previews

#Preview("Desktop") {
  DesktopView(model: .preview(in: .english))
    .frame(width: 900, height: 560)
    .background(LinearGradient(colors: [.blue, .purple, .orange], startPoint: .topLeading, endPoint: .bottomTrailing))
}

#Preview("Desktop, German, dark") {
  DesktopView(model: .preview(in: .german))
    .frame(width: 900, height: 560)
    .background(LinearGradient(colors: [.indigo, .black], startPoint: .top, endPoint: .bottom))
    .environment(\.locale, Locale(identifier: "de"))
    .preferredColorScheme(.dark)
}
