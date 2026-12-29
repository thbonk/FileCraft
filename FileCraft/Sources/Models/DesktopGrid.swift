/*
 * DesktopGrid.swift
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

/// A cell of the desktop grid, counted from the top right corner: column 0 is the rightmost column, row 0 the top row.
nonisolated internal struct DesktopCell: Codable, Hashable, Sendable {
  internal var column: Int
  internal var row: Int

  internal init(column: Int, row: Int) {
    self.column = column
    self.row = row
  }
}

/// The grid FileCraft's desktop places its items on, as Finder does: cells fill from the top right corner downward,
/// then leftward.
///
/// The grid only computes cells; the desktop's view places item views at `frame(of:)`. Every operation is linear in
/// the number of items and cells, so that a desktop with a thousand items lays out without delay.
nonisolated internal struct DesktopGrid: Hashable, Sendable {

  // MARK: - Properties

  /// The size of the visible area in points.
  internal let size: CGSize
  internal let cellSize: CGSize
  /// The number of columns and rows that fit the visible area, at least one each.
  internal let columns: Int
  internal let rows: Int

  /// The margin between the visible area's edges and the outer cells.
  internal static let margin: CGFloat = 8

  internal var cellCount: Int {
    columns * rows
  }

  // MARK: - Initialization

  internal init(size: CGSize, iconSize: Double, textSize: BrowserTextSize, labelPosition: LabelPosition) {
    self.init(size: size, cellSize: Self.cellSize(iconSize: iconSize, textSize: textSize, labelPosition: labelPosition))
  }

  internal init(size: CGSize, cellSize: CGSize) {
    self.size = size
    self.cellSize = cellSize
    let usable = CGSize(width: max(0, size.width - 2 * Self.margin), height: max(0, size.height - 2 * Self.margin))
    columns = max(1, Int(usable.width / max(1, cellSize.width)))
    rows = max(1, Int(usable.height / max(1, cellSize.height)))
  }

  /// The cell size for an icon size, a text size and a label position: room for the icon and two lines of the name
  /// below it, or the name beside it.
  internal static func cellSize(iconSize: Double, textSize: BrowserTextSize, labelPosition: LabelPosition) -> CGSize {
    let icon = CGFloat(iconSize)
    let lineHeight = Self.lineHeight(of: textSize)
    switch labelPosition {
    case .bottom:
      return CGSize(width: max(icon + 32, 96), height: icon + 8 + 2 * lineHeight + 16)
    case .right:
      return CGSize(width: icon + 180, height: max(icon + 8, 2 * lineHeight) + 12)
    }
  }

  /// The line height of item names in points, matching the fonts of `BrowserTextSize`.
  private static func lineHeight(of textSize: BrowserTextSize) -> CGFloat {
    switch textSize {
    case .small:
      15
    case .medium:
      16
    case .large:
      19
    }
  }

  // MARK: - Geometry

  /// Whether the cell lies within the visible area.
  internal func contains(_ cell: DesktopCell) -> Bool {
    (0..<columns).contains(cell.column) && (0..<rows).contains(cell.row)
  }

  /// The cell's frame in the visible area, origin top left.
  internal func frame(of cell: DesktopCell) -> CGRect {
    CGRect(
      x: size.width - Self.margin - CGFloat(cell.column + 1) * cellSize.width,
      y: Self.margin + CGFloat(cell.row) * cellSize.height,
      width: cellSize.width,
      height: cellSize.height)
  }

  /// The visible cell nearest to `point`, origin top left.
  internal func cell(nearest point: CGPoint) -> DesktopCell {
    let column = Int(((size.width - Self.margin - point.x) / cellSize.width).rounded(.down))
    let row = Int(((point.y - Self.margin) / cellSize.height).rounded(.down))
    return DesktopCell(column: min(max(column, 0), columns - 1), row: min(max(row, 0), rows - 1))
  }

  /// The cell at `index` in fill order: down the rightmost column, then down the next one to the left. Indexes beyond
  /// the visible cells continue in columns further left, outside the visible area.
  internal func cell(atFillIndex index: Int) -> DesktopCell {
    DesktopCell(column: index / rows, row: index % rows)
  }

  /// The cell's position in fill order.
  internal func fillIndex(of cell: DesktopCell) -> Int {
    cell.column * rows + cell.row
  }

  // MARK: - Layout

  /// Assigns a cell to every item.
  ///
  /// Items keep their remembered cell while it is visible and free. Items whose remembered cell lies outside the
  /// visible area take the free cell nearest to it, and items without a cell take the next free cell in fill order,
  /// in the order of `items`. The remembered cells are not changed, so that items return to them when the area grows.
  internal func layout<ID: Hashable>(_ items: [ID], remembered: [ID: DesktopCell]) -> [ID: DesktopCell] {
    var occupied = Set<DesktopCell>()
    var result: [ID: DesktopCell] = [:]
    result.reserveCapacity(items.count)
    var displaced: [(ID, DesktopCell)] = []
    // The number of visible cells taken; once all are, the search for a nearby free cell cannot succeed.
    var visibleOccupied = 0
    var overflowCursor = 0
    var unplaced: [ID] = []
    for item in items {
      guard let cell = remembered[item] else {
        unplaced.append(item)
        continue
      }
      if contains(cell), occupied.insert(cell).inserted {
        visibleOccupied += 1
        result[item] = cell
      } else if contains(cell) {
        // Two items remembered the same cell; the later one takes the next free cell.
        unplaced.append(item)
      } else {
        displaced.append((item, cell))
      }
    }
    for (item, cell) in displaced {
      let nearest = visibleOccupied < cellCount ? nearestFreeCell(to: clamped(cell), occupied: occupied) : nil
      let target = nearest ?? nextFreeCell(after: overflowCursor, occupied: occupied)
      if nearest == nil {
        // Cells only fill up, so the next search can start after this cell.
        overflowCursor = fillIndex(of: target) + 1
      }
      occupied.insert(target)
      if contains(target) {
        visibleOccupied += 1
      }
      result[item] = target
    }
    var cursor = 0
    for item in unplaced {
      let target = nextFreeCell(after: cursor, occupied: occupied)
      cursor = fillIndex(of: target) + 1
      occupied.insert(target)
      result[item] = target
    }
    return result
  }

  /// Places `items` in fill order, as Sort By and Clean Up do.
  internal func arranged<ID: Hashable>(_ items: [ID]) -> [ID: DesktopCell] {
    Dictionary(uniqueKeysWithValues: items.enumerated().map { ($1, cell(atFillIndex: $0)) })
  }

  /// Clean Up: moves the items into consecutive cells from the top right without changing their order in the grid.
  internal func cleanedUp<ID: Hashable>(_ cells: [ID: DesktopCell]) -> [ID: DesktopCell] {
    let ordered = cells.sorted { fillIndex(of: $0.value) < fillIndex(of: $1.value) }.map(\.key)
    return arranged(ordered)
  }

  /// The cell a dragged item snaps to when dropped at `point`: the free cell nearest to it. `occupied` must not
  /// contain the dragged item's own cell.
  internal func snap(_ point: CGPoint, occupied: Set<DesktopCell>) -> DesktopCell {
    nearestFreeCell(to: cell(nearest: point), occupied: occupied) ?? nextFreeCell(after: 0, occupied: occupied)
  }

  // MARK: - Navigation

  /// The item an arrow key moves to from the item in `cell`: the nearest item in that direction, preferring items in
  /// the same row or column. Nil when there is none.
  internal func neighbor<ID>(
    of cell: DesktopCell, moving direction: GridNavigation.Direction, in cells: [ID: DesktopCell]
  ) -> ID? {
    var best: (id: ID, distance: Int, offset: Int)?
    for (id, candidate) in cells {
      // Columns count from the right, so moving left increases the column.
      let (distance, offset) =
        switch direction {
        case .left:
          (candidate.column - cell.column, abs(candidate.row - cell.row))
        case .right:
          (cell.column - candidate.column, abs(candidate.row - cell.row))
        case .up:
          (cell.row - candidate.row, abs(candidate.column - cell.column))
        case .down:
          (candidate.row - cell.row, abs(candidate.column - cell.column))
        }
      guard distance > 0 else {
        continue
      }
      if let current = best, (offset, distance) >= (current.offset, current.distance) {
        continue
      }
      best = (id, distance, offset)
    }
    return best?.id
  }

  // MARK: - Private

  private func clamped(_ cell: DesktopCell) -> DesktopCell {
    DesktopCell(column: min(max(cell.column, 0), columns - 1), row: min(max(cell.row, 0), rows - 1))
  }

  /// The first free cell at or after `index` in fill order, continuing outside the visible area when it is full.
  private func nextFreeCell(after index: Int, occupied: Set<DesktopCell>) -> DesktopCell {
    var index = index
    while occupied.contains(cell(atFillIndex: index)) {
      index += 1
    }
    return cell(atFillIndex: index)
  }

  /// The free visible cell nearest to `origin`, searched in growing rings; nil when every visible cell is taken.
  private func nearestFreeCell(to origin: DesktopCell, occupied: Set<DesktopCell>) -> DesktopCell? {
    guard occupied.contains(origin) else {
      return origin
    }
    let maxRadius = max(columns, rows)
    for radius in 1...max(1, maxRadius) {
      var best: (cell: DesktopCell, distance: Int)?
      for column in (origin.column - radius)...(origin.column + radius) {
        for row in (origin.row - radius)...(origin.row + radius)
        where max(abs(column - origin.column), abs(row - origin.row)) == radius {
          let candidate = DesktopCell(column: column, row: row)
          guard contains(candidate), occupied.contains(candidate) == false else {
            continue
          }
          let distance = (column - origin.column) * (column - origin.column) + (row - origin.row) * (row - origin.row)
          if best == nil || distance < (best?.distance ?? .max) {
            best = (candidate, distance)
          }
        }
      }
      if let best {
        return best.cell
      }
    }
    return nil
  }
}
