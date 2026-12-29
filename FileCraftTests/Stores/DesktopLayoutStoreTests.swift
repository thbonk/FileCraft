/*
 * DesktopLayoutStoreTests.swift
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

internal struct DesktopLayoutStoreTests {

  private static let bottomLeft = DesktopCell(column: 9, row: 6)

  @Test
  internal func `Cells survive a relaunch`() async throws {
    let folder = try TemporaryDirectory()
    let storage = JSONFileStorage(fileURL: folder.url.appending(path: "DesktopLayout.json"))
    let store = DesktopLayoutStore(storage: storage)
    await store.loadIfNeeded()

    store.update(["file:1": Self.bottomLeft], presentKeys: ["file:1"], for: "1512x982")
    await store.waitForPendingWrites()
    let relaunched = DesktopLayoutStore(storage: storage)
    await relaunched.loadIfNeeded()

    #expect(relaunched.cells(for: "1512x982") == ["file:1": Self.bottomLeft])
  }

  @Test
  internal func `Each resolution keeps its own cells`() async throws {
    let folder = try TemporaryDirectory()
    let store = DesktopLayoutStore(storage: JSONFileStorage(fileURL: folder.url.appending(path: "L.json")))
    let resolution = DesktopLayoutStore.resolutionKey(for: CGSize(width: 1512, height: 982))
    let smaller = DesktopLayoutStore.resolutionKey(for: CGSize(width: 1024, height: 640))

    store.update(["file:1": Self.bottomLeft], presentKeys: ["file:1"], for: resolution)
    store.update(["file:1": DesktopCell(column: 0, row: 0)], presentKeys: ["file:1"], for: smaller)

    #expect(resolution == "1512x982")
    #expect(store.cells(for: resolution) == ["file:1": Self.bottomLeft])
    #expect(store.cells(for: smaller) == ["file:1": DesktopCell(column: 0, row: 0)])
    await store.waitForPendingWrites()
  }

  @Test
  internal func `A renamed file keeps its key`() async throws {
    let folder = try TemporaryDirectory()
    let notes = try folder.createFile("Notes.txt")
    let before = await DesktopItemKey.key(forFileAt: notes)

    let ideas = folder.url.appending(path: "Ideas.txt")
    try FileManager.default.moveItem(at: notes, to: ideas)
    let after = await DesktopItemKey.key(forFileAt: ideas)

    #expect(before.hasPrefix("file:"))
    #expect(before == after)
  }

  @Test
  internal func `Volumes are keyed by UUID, or by name without one`() {
    let url = URL(filePath: "/Volumes/Backup")

    #expect(DesktopItemKey.key(for: Volume(url: url, name: "Backup", uuid: "ABC")) == "volume:ABC")
    #expect(DesktopItemKey.key(for: Volume(url: url, name: "Backup")) == "volume-name:Backup")
  }

  @Test
  internal func `Cells of missing items are kept for 30 days, then dropped`() async throws {
    let folder = try TemporaryDirectory()
    let store = DesktopLayoutStore(storage: JSONFileStorage(fileURL: folder.url.appending(path: "L.json")))
    let start = Date(timeIntervalSinceReferenceDate: 0)
    store.update(["volume:DISK": Self.bottomLeft, "file:1": DesktopCell(column: 0, row: 0)], presentKeys: [], for: "R", now: start)

    store.update([:], presentKeys: ["file:1"], for: "R", now: start.addingTimeInterval(29 * 86_400))
    let after29Days = store.cells(for: "R")
    store.update([:], presentKeys: ["file:1"], for: "R", now: start.addingTimeInterval(31 * 86_400))

    #expect(after29Days["volume:DISK"] == Self.bottomLeft)
    #expect(store.cells(for: "R") == ["file:1": DesktopCell(column: 0, row: 0)])
    await store.waitForPendingWrites()
  }

  @Test
  internal func `Reset forgets every cell and deletes the file`() async throws {
    let folder = try TemporaryDirectory()
    let fileURL = folder.url.appending(path: "DesktopLayout.json")
    let store = DesktopLayoutStore(storage: JSONFileStorage(fileURL: fileURL))
    store.update(["file:1": Self.bottomLeft], presentKeys: [], for: "R")
    await store.waitForPendingWrites()

    store.reset()
    await store.waitForPendingWrites()

    #expect(store.cells(for: "R").isEmpty)
    #expect(FileManager.default.fileExists(atPath: fileURL.path(percentEncoded: false)) == false)
  }
}
