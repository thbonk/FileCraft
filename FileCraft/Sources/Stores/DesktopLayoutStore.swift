/*
 * DesktopLayoutStore.swift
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

/// The cells of the desktop's items, remembered per display resolution, in `DesktopLayout.json` in Application Support.
///
/// Items are identified by keys that survive renames: the file identifier of files and folders and the UUID of
/// volumes, with the name as fallback (`DesktopItemKey`). Cells of items that are gone are kept for 30 days, so that
/// a disk plugged in again returns to its cell.
internal final class DesktopLayoutStore {

  // MARK: - Types

  nonisolated private struct Entry: Codable, Equatable {
    var cell: DesktopCell
    /// When the item was last on the desktop.
    var lastSeen: Date
  }

  nonisolated private struct Contents: Codable {
    var version: Int
    /// Entries by resolution key, then by item key.
    var tables: [String: [String: Entry]]
  }

  // MARK: - Properties

  /// The store of the app.
  internal static let shared = DesktopLayoutStore(storage: JSONFileStorage(fileName: "DesktopLayout.json"))
  /// How long the cells of items that are no longer on the desktop are kept.
  internal static let retention: Duration = .seconds(30 * 24 * 60 * 60)
  private static let currentVersion = 1

  private var tables: [String: [String: Entry]] = [:]
  private let writer: StoreWriter?
  private var hasLoaded = false

  // MARK: - Initialization

  internal init(storage: JSONFileStorage) {
    writer = StoreWriter(storage: storage)
  }

  /// A store that keeps cells only in memory, for previews.
  internal init() {
    writer = nil
  }

  // MARK: - Loading

  /// Reads the file once; files of another version are ignored.
  internal func loadIfNeeded() async {
    guard hasLoaded == false else {
      return
    }
    hasLoaded = true
    let data = await writer?.read()
    if let data, let stored = try? JSONDecoder().decode(Contents.self, from: data), stored.version == Self.currentVersion {
      tables = stored.tables
    }
  }

  // MARK: - Resolutions

  /// The key of a resolution's table, such as "1512x982".
  nonisolated internal static func resolutionKey(for size: CGSize) -> String {
    "\(Int(size.width.rounded()))x\(Int(size.height.rounded()))"
  }

  // MARK: - Cells

  /// The remembered cells for `resolution` by item key.
  internal func cells(for resolution: String) -> [String: DesktopCell] {
    (tables[resolution] ?? [:]).mapValues(\.cell)
  }

  /// Remembers `cells` for `resolution`, marks the items of `presentKeys` as seen at `now`, and drops the entries of
  /// items not seen for longer than `retention`.
  internal func update(
    _ cells: [String: DesktopCell], presentKeys: Set<String>, for resolution: String, now: Date = .now
  ) {
    var table = tables[resolution] ?? [:]
    let original = table
    for (key, cell) in cells {
      table[key] = Entry(cell: cell, lastSeen: now)
    }
    for key in presentKeys {
      table[key]?.lastSeen = now
    }
    let cutoff = now.addingTimeInterval(-TimeInterval(Self.retention.components.seconds))
    table = table.filter { $0.value.lastSeen >= cutoff }
    guard table != original else {
      return
    }
    tables[resolution] = table
    save()
  }

  /// Forgets every remembered cell and deletes the file, as Reset All Settings does.
  internal func reset() {
    tables = [:]
    writer?.delete()
  }

  /// Waits until every change so far is written to the file.
  internal func waitForPendingWrites() async {
    await writer?.waitForPendingWrites()
  }

  // MARK: - Private

  private func save() {
    guard let writer else {
      return
    }
    let contents = Contents(version: Self.currentVersion, tables: tables)
    guard let data = try? JSONEncoder().encode(contents) else {
      return
    }
    writer.write(data)
  }
}

/// The keys under which `DesktopLayoutStore` remembers the cells of desktop items.
nonisolated internal enum DesktopItemKey {

  /// The key of an item in the Desktop folder: its file identifier, which stays the same when the item is renamed,
  /// or its name when the file system has none.
  @concurrent
  internal static func key(forFileAt url: URL) async -> String {
    fileKey(url)
  }

  /// The keys of several items in the Desktop folder, by URL.
  @concurrent
  internal static func keys(forFilesAt urls: [URL]) async -> [URL: String] {
    Dictionary(urls.map { ($0, fileKey($0)) }) { first, _ in first }
  }

  private static func fileKey(_ url: URL) -> String {
    let identifier = try? url.resourceValues(forKeys: [.fileIdentifierKey]).fileIdentifier
    return identifier.map { "file:\($0)" } ?? key(forName: url.lastPathComponent)
  }

  /// The key of a volume: its UUID, or its name for volumes without one.
  internal static func key(for volume: Volume) -> String {
    volume.uuid.map { "volume:\($0)" } ?? "volume-name:\(volume.name)"
  }

  internal static func key(forName name: String) -> String {
    "name:\(name)"
  }
}
