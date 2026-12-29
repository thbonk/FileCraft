/*
 * DesktopOptionsView.swift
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

/// The desktop options: which volumes the desktop shows, and the size and position of icons and names. Changes apply
/// to the desktop immediately, which reads the same settings.
internal struct DesktopOptionsView: View {

  // MARK: - Properties

  @AppStorage(SettingsKeys.desktopShowsInternalDisks.name)
  private var showsInternalDisks = SettingsKeys.desktopShowsInternalDisks.defaultValue
  @AppStorage(SettingsKeys.desktopShowsExternalDisks.name)
  private var showsExternalDisks = SettingsKeys.desktopShowsExternalDisks.defaultValue
  @AppStorage(SettingsKeys.desktopShowsDiskImages.name)
  private var showsDiskImages = SettingsKeys.desktopShowsDiskImages.defaultValue
  @AppStorage(SettingsKeys.desktopShowsServers.name) private var showsServers = SettingsKeys.desktopShowsServers.defaultValue
  @AppStorage(SettingsKeys.desktopIconSize.name) private var iconSize = SettingsKeys.desktopIconSize.defaultValue
  @AppStorage(SettingsKeys.desktopTextSize.name) private var textSize = SettingsKeys.desktopTextSize.defaultValue
  @AppStorage(SettingsKeys.desktopLabelPosition.name)
  private var labelPosition = SettingsKeys.desktopLabelPosition.defaultValue

  // MARK: - Body

  internal var body: some View {
    let size = Int(iconSize)
    Form {
      Section("Show on Desktop") {
        Toggle("Internal disks", isOn: $showsInternalDisks)
        Toggle("External disks", isOn: $showsExternalDisks)
        Toggle("Disk images", isOn: $showsDiskImages)
        Toggle("Connected servers", isOn: $showsServers)
      }
      Section {
        LabeledContent {
          Slider(value: $iconSize, in: ViewSettings.iconSizeRange, step: 8)
            .accessibilityLabel(Text("Icon Size"))
        } label: {
          Text("Icon Size")
          Text(verbatim: "\(size) × \(size)")
        }
        Picker("Text Size", selection: $textSize) {
          ForEach(BrowserTextSize.allCases, id: \.self) { size in
            Text(size.title).tag(size)
          }
        }
        Picker("Label Position", selection: $labelPosition) {
          ForEach(LabelPosition.allCases, id: \.self) { position in
            Text(position.title).tag(position)
          }
        }
        .pickerStyle(.segmented)
      }
    }
    .formStyle(.grouped)
    .fixedSize(horizontal: false, vertical: true)
    .frame(width: 340)
  }
}

#Preview("English") {
  DesktopOptionsView()
}

#Preview("German, Dark") {
  DesktopOptionsView()
    .environment(\.locale, Locale(identifier: "de"))
    .preferredColorScheme(.dark)
}
