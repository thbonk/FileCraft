/*
 * DirectoryListingTests.swift
 * FileCraftTests
 *
 * Created by Thomas Bonk on 2026-10-31.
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

import Foundation
import Testing
@testable import FileCraft

internal struct DirectoryListingTests {

  // MARK: - Tests

  @Test
  internal func `Computer lists the mounted volumes, starting with the startup volume`() async throws {
    let listing = DirectoryListing()

    await listing.loadVolumes()

    let startupVolume = try #require(listing.items.first { $0.id == "/" })
    #expect(listing.state == .loaded)
    #expect(startupVolume.isDirectory)
    #expect(startupVolume.localizedName.isEmpty == false)
  }

  @Test
  internal func `The desktop location is the Desktop folder, named Desktop`() {
    #expect(Location.userDesktop.folderURL?.comparablePath == StandardLocation.desktop.url()?.comparablePath)
    #expect(Location.userDesktop.displayName == String(localized: "Desktop"))
  }

  @Test
  internal func `The desktop shows volumes first, then the Desktop folder, and follows new files and mounted volumes`() async throws {
    let desktopFolder = try TemporaryDirectory()
    try desktopFolder.createFile("Notes.txt")
    let volumeFolder = try TemporaryDirectory()
    let volume = Volume(url: volumeFolder.url, name: "Backup", isInternal: false)
    let (volumes, continuation) = AsyncStream.makeStream(of: [Volume].self)
    continuation.yield([])
    let listing = DirectoryListing()

    let observation = Task {
      await listing.observeDesktop(desktopFolder.url, includingHiddenItems: false, volumes: volumes)
    }
    defer { observation.cancel() }

    try await waitUntil { listing.items.map(\.name) == ["Notes.txt"] }
    try desktopFolder.createFile("Ideas.txt")
    try await waitUntil { Set(listing.items.map(\.name)) == ["Notes.txt", "Ideas.txt"] }
    continuation.yield([volume])
    try await waitUntil { listing.items.first?.url.comparablePath == volumeFolder.url.comparablePath }

    #expect(listing.items.count == 3)
    #expect(listing.desktopVolumes[try #require(listing.items.first).id] == volume)
    continuation.yield([])
    try await waitUntil { listing.items.count == 2 }
    #expect(listing.desktopVolumes.isEmpty)
  }

  /// Waits up to two seconds, the time the desktop spec allows for changes to appear.
  private func waitUntil(_ condition: () -> Bool) async throws {
    let deadline = ContinuousClock.now + .seconds(2)
    while condition() == false {
      try #require(ContinuousClock.now < deadline, "Timed out")
      try await Task.sleep(for: .milliseconds(20))
    }
  }
}
