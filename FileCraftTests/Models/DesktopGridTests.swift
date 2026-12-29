/*
 * DesktopGridTests.swift
 * FileCraftTests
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
import Testing
@testable import FileCraft

internal struct DesktopGridTests {

  /// Four columns and three rows of 100 × 100 points, plus the margins.
  private let grid = DesktopGrid(
    size: CGSize(width: 400 + 2 * DesktopGrid.margin, height: 300 + 2 * DesktopGrid.margin),
    cellSize: CGSize(width: 100, height: 100))

  // MARK: - Geometry

  @Test
  internal func `Cell size follows icon size, text size and label position`() {
    let small = DesktopGrid.cellSize(iconSize: 64, textSize: .medium, labelPosition: .bottom)
    let large = DesktopGrid.cellSize(iconSize: 128, textSize: .medium, labelPosition: .bottom)
    let largeText = DesktopGrid.cellSize(iconSize: 64, textSize: .large, labelPosition: .bottom)
    let right = DesktopGrid.cellSize(iconSize: 64, textSize: .medium, labelPosition: .right)

    #expect(large.width > small.width && large.height > small.height)
    #expect(largeText.height > small.height)
    #expect(right.width > small.width && right.height < small.height)
  }

  @Test
  internal func `Columns fill from the top right corner downward, then leftward`() {
    #expect(grid.columns == 4 && grid.rows == 3)
    #expect(grid.cell(atFillIndex: 0) == DesktopCell(column: 0, row: 0))
    #expect(grid.cell(atFillIndex: 2) == DesktopCell(column: 0, row: 2))
    #expect(grid.cell(atFillIndex: 3) == DesktopCell(column: 1, row: 0))
    #expect(grid.frame(of: DesktopCell(column: 0, row: 0)).maxX == grid.size.width - DesktopGrid.margin)
    #expect(grid.frame(of: DesktopCell(column: 0, row: 0)).minY == DesktopGrid.margin)
  }

  @Test
  internal func `A point maps to the cell under it, clamped to the visible area`() {
    let topRight = grid.frame(of: DesktopCell(column: 0, row: 0))

    #expect(grid.cell(nearest: CGPoint(x: topRight.midX, y: topRight.midY)) == DesktopCell(column: 0, row: 0))
    #expect(grid.cell(nearest: CGPoint(x: -500, y: 5_000)) == DesktopCell(column: 3, row: 2))
  }

  // MARK: - Layout

  @Test
  internal func `Remembered cells stay and new items take the next free cells`() {
    let layout = grid.layout(["A", "B", "C"], remembered: ["B": DesktopCell(column: 0, row: 0)])

    #expect(layout["B"] == DesktopCell(column: 0, row: 0))
    #expect(layout["A"] == DesktopCell(column: 0, row: 1))
    #expect(layout["C"] == DesktopCell(column: 0, row: 2))
  }

  @Test
  internal func `Items outside a smaller area move inside, and return when it grows again`() {
    let remembered = ["A": DesktopCell(column: 3, row: 2), "B": DesktopCell(column: 3, row: 1)]
    let smaller = DesktopGrid(
      size: CGSize(width: 200 + 2 * DesktopGrid.margin, height: 200 + 2 * DesktopGrid.margin),
      cellSize: CGSize(width: 100, height: 100))

    let shrunk = smaller.layout(["A", "B"], remembered: remembered)
    let restored = grid.layout(["A", "B"], remembered: remembered)

    #expect(shrunk.values.allSatisfy(smaller.contains))
    #expect(Set(shrunk.values).count == 2)
    #expect(shrunk["A"] == DesktopCell(column: 1, row: 1))
    #expect(restored == remembered)
  }

  @Test
  internal func `Two items that remembered the same cell do not overlap`() {
    let cell = DesktopCell(column: 1, row: 1)

    let layout = grid.layout(["A", "B"], remembered: ["A": cell, "B": cell])

    #expect(layout["A"] == cell)
    #expect(layout["B"] != cell)
  }

  @Test
  internal func `A dropped item snaps to the nearest free cell`() {
    let target = grid.frame(of: DesktopCell(column: 2, row: 1))
    let point = CGPoint(x: target.midX, y: target.midY)

    #expect(grid.snap(point, occupied: []) == DesktopCell(column: 2, row: 1))
    let snapped = grid.snap(point, occupied: [DesktopCell(column: 2, row: 1)])
    #expect(max(abs(snapped.column - 2), abs(snapped.row - 1)) == 1)
  }

  @Test
  internal func `Sort By arranges in order and Clean Up closes gaps without changing the order`() {
    let arranged = grid.arranged(["C", "A", "B"])
    let cleanedUp = grid.cleanedUp(["X": DesktopCell(column: 2, row: 2), "Y": DesktopCell(column: 0, row: 1)])

    #expect(arranged["C"] == DesktopCell(column: 0, row: 0))
    #expect(arranged["B"] == DesktopCell(column: 0, row: 2))
    #expect(cleanedUp == ["Y": DesktopCell(column: 0, row: 0), "X": DesktopCell(column: 0, row: 1)])
  }

  @Test
  internal func `Arrow keys move to the nearest item in that direction`() {
    let cells = [
      "start": DesktopCell(column: 1, row: 1),
      "left": DesktopCell(column: 3, row: 1),
      "leftUp": DesktopCell(column: 2, row: 0),
      "below": DesktopCell(column: 1, row: 2),
      "right": DesktopCell(column: 0, row: 1),
    ]
    let start = DesktopCell(column: 1, row: 1)

    #expect(grid.neighbor(of: start, moving: .left, in: cells) == "left")
    #expect(grid.neighbor(of: start, moving: .right, in: cells) == "right")
    #expect(grid.neighbor(of: start, moving: .down, in: cells) == "below")
    #expect(grid.neighbor(of: start, moving: .up, in: cells) == "leftUp")
    #expect(grid.neighbor(of: DesktopCell(column: 1, row: 2), moving: .down, in: cells) == nil)
  }

  @Test
  internal func `A thousand items lay out within 50 ms`() {
    let large = DesktopGrid(size: CGSize(width: 1512, height: 982), iconSize: 64, textSize: .medium, labelPosition: .bottom)
    let items = (0..<1_000).map { "Item \($0)" }
    var remembered: [String: DesktopCell] = [:]
    for (index, item) in items.enumerated() where index.isMultiple(of: 2) {
      remembered[item] = DesktopCell(column: index % 30, row: index % 9)
    }

    let start = ContinuousClock.now
    let layout = large.layout(items, remembered: remembered)
    let elapsed = ContinuousClock.now - start

    #expect(layout.count == 1_000)
    #expect(Set(layout.values).count == 1_000)
    #expect(elapsed < .milliseconds(50))
  }
}
