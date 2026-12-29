/*
 * DesktopVolumeFilter.swift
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

import Foundation

/// The kinds of volumes the desktop options let the user show or hide, as Finder's "Show these items on the desktop".
nonisolated internal enum DesktopVolumeKind: CaseIterable, Hashable, Sendable {
  case internalDisk
  case externalDisk
  case diskImage
  case server

  /// The kind of a volume: network volumes are servers, then disk images, then internal or external disks.
  internal init(_ volume: Volume) {
    if volume.isLocal == false {
      self = .server
    } else if volume.isDiskImage {
      self = .diskImage
    } else if volume.isInternal {
      self = .internalDisk
    } else {
      self = .externalDisk
    }
  }
}

/// Decides which mounted volumes the desktop shows.
nonisolated internal struct DesktopVolumeFilter: Hashable, Sendable {

  // MARK: - Properties

  internal var shownKinds: Set<DesktopVolumeKind>

  // MARK: - Initialization

  internal init(shownKinds: Set<DesktopVolumeKind> = [.internalDisk, .externalDisk, .diskImage]) {
    self.shownKinds = shownKinds
  }

  /// The filter chosen in the desktop options.
  internal init(settings: SettingsStore) {
    var kinds: Set<DesktopVolumeKind> = []
    if settings.value(for: SettingsKeys.desktopShowsInternalDisks) {
      kinds.insert(.internalDisk)
    }
    if settings.value(for: SettingsKeys.desktopShowsExternalDisks) {
      kinds.insert(.externalDisk)
    }
    if settings.value(for: SettingsKeys.desktopShowsDiskImages) {
      kinds.insert(.diskImage)
    }
    if settings.value(for: SettingsKeys.desktopShowsServers) {
      kinds.insert(.server)
    }
    self.init(shownKinds: kinds)
  }

  // MARK: - Filtering

  /// Whether the desktop shows the volume.
  internal func shows(_ volume: Volume) -> Bool {
    shownKinds.contains(DesktopVolumeKind(volume))
  }

  /// The volumes the desktop shows, in their given order.
  internal func filter(_ volumes: [Volume]) -> [Volume] {
    volumes.filter(shows)
  }
}
