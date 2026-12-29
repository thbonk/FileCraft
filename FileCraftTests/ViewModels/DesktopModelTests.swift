/*
 * DesktopModelTests.swift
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
import Synchronization
import Testing
@testable import FileCraft

/// The desktop's model on a temporary Desktop folder, with a fake Trash; the tests never touch `~/Desktop`.
@Suite(.timeLimit(.minutes(1)))
internal final class DesktopModelTests {

  // MARK: - Properties

  private let suiteName = "FileCraftTests.\(UUID().uuidString)"
  private let defaults: UserDefaults

  internal init() throws {
    defaults = try #require(UserDefaults(suiteName: suiteName))
  }

  isolated deinit {
    defaults.removePersistentDomain(forName: suiteName)
  }

  // MARK: - Commands

  @Test
  internal func `New Folder creates the folder in the Desktop folder`() async throws {
    let directory = try TemporaryDirectory()
    let fixture = try await DesktopFixture(in: directory, defaults: defaults)
    let name = UniqueNameGenerator().untitledFolderName(existingNames: [DesktopFixture.trashName, "DesktopLayout.json"])

    await fixture.model.fileCommands.newFolder()

    #expect(fixture.model.fileCommands.canCreateItems)
    #expect(FileManager.default.fileExists(atPath: fixture.desktop.appending(path: name).path(percentEncoded: false)))
  }

  @Test
  internal func `Paste copies items into the Desktop folder`() async throws {
    let directory = try TemporaryDirectory()
    let fixture = try await DesktopFixture(in: directory, defaults: defaults)
    let report = try directory.createFile("Report.pdf")

    await fixture.model.fileCommands.paste([report])

    #expect(FileManager.default.fileExists(atPath: fixture.desktop.appending(path: "Report.pdf").path(percentEncoded: false)))
  }

  @Test
  internal func `Move to Trash moves desktop items to the Trash`() async throws {
    let directory = try TemporaryDirectory()
    let fixture = try await DesktopFixture(in: directory, defaults: defaults)
    let notes = try directory.createFile("Desktop/Notes.txt")

    await fixture.model.fileCommands.moveToTrash([notes])

    #expect(FileManager.default.fileExists(atPath: notes.path(percentEncoded: false)) == false)
    #expect(FileManager.default.fileExists(atPath: fixture.trash.appending(path: "Notes.txt").path(percentEncoded: false)))
  }

  @Test
  internal func `Folders open in a new browser window and the desktop never navigates`() async throws {
    let directory = try TemporaryDirectory()
    let fixture = try await DesktopFixture(in: directory, defaults: defaults)
    let projects = try directory.createFolder("Desktop/Projects")
    let item = try await FileSystemService().item(at: projects)

    fixture.model.tab.open(item)
    // Taken without suspending, so that tests running in parallel cannot take it first.
    let requested = NewWindowQueue.pop()

    #expect(requested?.folderURL?.lastPathComponent == "Projects")
    #expect(fixture.model.newWindowRequest == 1)
    #expect(fixture.model.tab.folderURL?.comparablePath == fixture.desktop.comparablePath)
  }

  @Test
  internal func `Move to Trash ejects an ejectable volume and leaves the startup disk alone`() async throws {
    let directory = try TemporaryDirectory()
    let imageRoot = try directory.createFolder("Installer")
    let image = Volume(url: imageRoot, name: "Installer", isEjectable: true, isInternal: false, isDiskImage: true)
    let startup = Volume(url: URL(filePath: "/"), name: "Macintosh HD", isRootFileSystem: true)
    let ejected = EjectedURLs()
    let fixture = try await DesktopFixture(
      in: directory, defaults: defaults, volumes: [image, startup],
      ejectVolume: { url in
        ejected.record(url)
        return .ejected
      })

    await fixture.model.fileCommands.moveToTrash([imageRoot, URL(filePath: "/")])

    #expect(ejected.urls.map(\.comparablePath) == [imageRoot.comparablePath])
    #expect(FileManager.default.fileExists(atPath: imageRoot.path(percentEncoded: false)))
    #expect(fixture.model.fileCommands.failure == nil)
    #expect(fixture.model.fileCommands.trashFailures.isEmpty)
  }

  // MARK: - Layout

  @Test
  internal func `Items fill from the top right and a moved item keeps its cell after a relaunch`() async throws {
    let directory = try TemporaryDirectory()
    try directory.createFolder("Desktop")
    let notes = try directory.createFile("Desktop/Notes.txt")
    try directory.createFile("Desktop/Ideas.txt")
    let fixture = try await DesktopFixture(in: directory, defaults: defaults, listsDesktop: true)

    await fixture.model.relayout()
    let notesID = try #require(fixture.model.tab.visibleItems.first { $0.name == "Notes.txt" }?.id)
    let firstCells = Set(fixture.model.cells.values)
    let bottomLeft = fixture.model.grid.frame(
      of: DesktopCell(column: fixture.model.grid.columns - 1, row: fixture.model.grid.rows - 1))
    fixture.model.move([notesID], to: CGPoint(x: bottomLeft.midX, y: bottomLeft.midY))
    await fixture.layoutStore.waitForPendingWrites()

    let relaunched = try await DesktopFixture(in: directory, defaults: defaults, listsDesktop: true)
    await relaunched.model.relayout()

    #expect(firstCells == [DesktopCell(column: 0, row: 0), DesktopCell(column: 0, row: 1)])
    let relaunchedID = relaunched.model.tab.visibleItems.first { $0.url.comparablePath == notes.comparablePath }?.id
    #expect(relaunchedID.flatMap { relaunched.model.cells[$0] } == DesktopCell(
      column: fixture.model.grid.columns - 1, row: fixture.model.grid.rows - 1))
  }

  @Test
  internal func `A renamed item keeps its cell`() async throws {
    let directory = try TemporaryDirectory()
    try directory.createFolder("Desktop")
    let notes = try directory.createFile("Desktop/Notes.txt")
    let fixture = try await DesktopFixture(in: directory, defaults: defaults, listsDesktop: true)
    await fixture.model.relayout()
    let target = DesktopCell(column: 2, row: 1)
    let frame = fixture.model.grid.frame(of: target)
    let notesID = try #require(fixture.model.tab.visibleItems.first { $0.name == "Notes.txt" }?.id)
    fixture.model.move([notesID], to: CGPoint(x: frame.midX, y: frame.midY))
    await fixture.layoutStore.waitForPendingWrites()

    let ideas = fixture.desktop.appending(path: "Ideas.txt")
    try FileManager.default.moveItem(at: notes, to: ideas)
    let renamed = try await DesktopFixture(in: directory, defaults: defaults, listsDesktop: true)
    await renamed.model.relayout()

    let ideasID = try #require(renamed.model.tab.visibleItems.first { $0.name == "Ideas.txt" }?.id)
    #expect(renamed.model.cells[ideasID] == target)
  }

  @Test
  internal func `Sort By name arranges the items in name order`() async throws {
    let directory = try TemporaryDirectory()
    try directory.createFolder("Desktop")
    for name in ["c.txt", "a.txt", "b.txt"] {
      try directory.createFile("Desktop/\(name)")
    }
    let fixture = try await DesktopFixture(in: directory, defaults: defaults, listsDesktop: true)

    await fixture.model.sort(by: .name)

    let byCell = fixture.model.itemOrder.compactMap { id in fixture.model.tab.visibleItems.first { $0.id == id }?.name }
    #expect(byCell == ["a.txt", "b.txt", "c.txt"])
    #expect(SettingsStore(defaults: defaults).value(for: SettingsKeys.desktopSortOrder) == .name)
  }
}

/// A desktop model on `Desktop` in a temporary folder, with its own layout store, settings and Trash.
private struct DesktopFixture {

  static let trashName = ".FakeTrash"

  let desktop: URL
  let trash: URL
  let layoutStore: DesktopLayoutStore
  let model: DesktopModel

  init(
    in directory: TemporaryDirectory,
    defaults: UserDefaults,
    listsDesktop: Bool = false,
    volumes: [Volume] = [],
    ejectVolume: @escaping @Sendable (URL) async -> EjectResult = { _ in .ejected }
  ) async throws {
    desktop = try directory.createFolder("Desktop")
    trash = try directory.createFolder(Self.trashName)
    // A new store on the same file, as after a relaunch.
    layoutStore = DesktopLayoutStore(storage: JSONFileStorage(fileURL: directory.url.appending(path: "DesktopLayout.json")))
    await layoutStore.loadIfNeeded()
    let items = listsDesktop ? try await FileSystemService().contentsOfDirectory(at: desktop, includingHiddenItems: false) : []
    let trash = trash
    let commands = FileCommandModel(
      trash: TrashService { urls in
        var trashed: [URL: URL] = [:]
        for url in urls {
          let target = trash.appending(path: url.lastPathComponent)
          if (try? FileManager.default.moveItem(at: url, to: target)) != nil {
            trashed[url] = target
          }
        }
        return trashed
      },
      putBackStore: PutBackStore(storage: JSONFileStorage(fileURL: directory.url.appending(path: "PutBack.json"))),
      operations: OperationQueueModel(engine: FileOperationEngine()),
      settings: SettingsStore(defaults: defaults),
      volumes: { volumes },
      clipboard: FileClipboard(),
      pasteboardURLs: { [] },
      ejectVolume: ejectVolume)
    model = DesktopModel(
      location: .desktop(try FileReference(url: desktop)),
      settings: SettingsStore(defaults: defaults),
      layoutStore: layoutStore,
      listing: DirectoryListing(staticItems: items),
      fileCommands: commands,
      size: CGSize(width: 1512, height: 982))
  }
}

/// The URLs a fake eject received.
nonisolated private final class EjectedURLs: Sendable {

  private let storage = Mutex<[URL]>([])

  var urls: [URL] {
    storage.withLock { $0 }
  }

  func record(_ url: URL) {
    storage.withLock { $0.append(url) }
  }
}
