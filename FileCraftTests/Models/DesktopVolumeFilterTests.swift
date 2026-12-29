/*
 * DesktopVolumeFilterTests.swift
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

import Foundation
import Testing
@testable import FileCraft

internal final class DesktopVolumeFilterTests {

  // MARK: - Fixtures

  private static let startup = Volume(url: URL(filePath: "/"), name: "Macintosh HD", isRootFileSystem: true)
  private static let external = Volume(
    url: URL(filePath: "/Volumes/Backup"), name: "Backup", isEjectable: true, isRemovable: true, isInternal: false)
  private static let diskImage = Volume(
    url: URL(filePath: "/Volumes/Installer"), name: "Installer", isEjectable: true, isInternal: false, isDiskImage: true)
  private static let server = Volume(url: URL(filePath: "/Volumes/Share"), name: "Share", isLocal: false)
  private static let all = [startup, external, diskImage, server]

  private let suiteName = "FileCraftTests.\(UUID().uuidString)"
  private let defaults: UserDefaults

  internal init() throws {
    defaults = try #require(UserDefaults(suiteName: suiteName))
  }

  isolated deinit {
    defaults.removePersistentDomain(forName: suiteName)
  }

  // MARK: - Tests

  @Test
  internal func `Volumes are classified by locality, disk image and internal`() {
    #expect(DesktopVolumeKind(Self.startup) == .internalDisk)
    #expect(DesktopVolumeKind(Self.external) == .externalDisk)
    #expect(DesktopVolumeKind(Self.diskImage) == .diskImage)
    #expect(DesktopVolumeKind(Self.server) == .server)
  }

  @Test
  internal func `By default the desktop shows disks and disk images but not servers`() {
    let filter = DesktopVolumeFilter(settings: SettingsStore(defaults: defaults))

    #expect(filter.filter(Self.all).map(\.name) == ["Macintosh HD", "Backup", "Installer"])
  }

  @Test
  internal func `The desktop options choose the kinds shown`() {
    let settings = SettingsStore(defaults: defaults)
    settings.set(false, for: SettingsKeys.desktopShowsInternalDisks)
    settings.set(false, for: SettingsKeys.desktopShowsDiskImages)
    settings.set(true, for: SettingsKeys.desktopShowsServers)

    let filter = DesktopVolumeFilter(settings: settings)

    #expect(filter.filter(Self.all).map(\.name) == ["Backup", "Share"])
  }
}
