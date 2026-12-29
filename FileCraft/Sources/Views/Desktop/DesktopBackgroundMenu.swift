/*
 * DesktopBackgroundMenu.swift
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

import SwiftUI

/// The menu of the desktop's empty area: new items, Paste, Get Info for the Desktop folder, Sort By, Clean Up, the
/// desktop options and the wallpaper.
internal struct DesktopBackgroundMenu: View {

  // MARK: - Properties

  internal let model: DesktopModel

  @Environment(\.openWindow) private var openWindow
  @Environment(\.openURL) private var openURL

  /// The Wallpaper pane of System Settings.
  private static let wallpaperSettings =
    URL(string: "x-apple.systempreferences:com.apple.Wallpaper-Settings.extension")
    ?? URL(filePath: "/System/Applications/System Settings.app")

  // MARK: - Body

  internal var body: some View {
    if let folder = model.tab.folderURL {
      Button("New Folder") {
        run { await $0.newFolder(in: folder) }
      }
      Button("New Text File") {
        run { await $0.newTextFile(in: folder) }
      }
      Button("Paste") {
        let urls = PasteboardActions.fileURLs()
        run { await $0.paste(urls, into: folder) }
      }
      .disabled(PasteboardActions.fileURLs().isEmpty)
      Button("Get Info") {
        model.infoWindowRequest = [try? FileReference(url: folder)].compactMap { $0 }
      }
      Divider()
    }
    Picker("Sort By", selection: sortOrder) {
      ForEach(DesktopSortOrder.allCases, id: \.self) { order in
        Text(order.title).tag(order)
      }
    }
    Button("Clean Up") {
      model.cleanUp()
    }
    Divider()
    Button("Desktop Options…") {
      openWindow(id: DesktopView.optionsWindowID)
    }
    Button("Change Wallpaper…") {
      openURL(Self.wallpaperSettings)
    }
  }

  // MARK: - Private

  private var sortOrder: Binding<DesktopSortOrder> {
    Binding {
      model.sortOrder
    } set: { order in
      Task { await model.sort(by: order) }
    }
  }

  private func run(_ command: @escaping @MainActor (FileCommandModel) async -> Void) {
    let commands = model.fileCommands
    Task {
      await command(commands)
    }
  }
}

extension DesktopSortOrder {
  /// The localized name shown in Sort By.
  internal var title: LocalizedStringResource {
    switch self {
    case .none:
      "None"
    case .name:
      "Name"
    case .kind:
      "Kind"
    case .dateModified:
      "Date Modified"
    case .dateAdded:
      "Date Added"
    case .size:
      "Size"
    case .tags:
      "Tags"
    }
  }
}

#Preview {
  Menu("Desktop") {
    DesktopBackgroundMenu(model: .preview(in: .english))
  }
  .padding()
}
