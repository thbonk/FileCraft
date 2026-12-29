/*
 * DesktopWindowConfigurator.swift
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

import AppKit
import SwiftUI

/// Gives the desktop's window the settings SwiftUI does not offer (design decision D2 of `add-filecraft-desktop`,
/// approved by the project owner on 2026-12-29): on every Space, in place in Mission Control and Show Desktop, out of
/// ⌘` cycling and the Window menu, transparent, and covering the main display below the menu bar.
///
/// It lies in the desktop's background with no size and applies the settings again when the displays change and when
/// the window becomes key, because SwiftUI may reset them.
internal struct DesktopWindowConfigurator: NSViewRepresentable {

  internal func makeNSView(context: Context) -> DesktopWindowConfiguratorView {
    DesktopWindowConfiguratorView()
  }

  internal func updateNSView(_ view: DesktopWindowConfiguratorView, context: Context) {}
}

/// Reaches the hosting window of the desktop and configures it.
internal final class DesktopWindowConfiguratorView: NSView {

  // MARK: - Properties

  private var observations: [Task<Void, Never>] = []

  // MARK: - NSView

  override internal func hitTest(_ point: NSPoint) -> NSView? {
    nil
  }

  override internal func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    observations.forEach { $0.cancel() }
    observations = []
    guard let window else {
      return
    }
    Self.configure(window)
    observations = [
      NSApplication.didChangeScreenParametersNotification,
      NSWindow.didBecomeKeyNotification,
    ].map { name in
      Task { [weak self] in
        for await _ in NotificationCenter.default.notifications(named: name) {
          if let window = self?.window {
            Self.configure(window)
          }
        }
      }
    }
  }

  // MARK: - Configuration

  /// Applies the desktop's window settings and moves the window onto the main display's visible area.
  internal static func configure(_ window: NSWindow) {
    window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
    window.isExcludedFromWindowsMenu = true
    window.isOpaque = false
    window.backgroundColor = .clear
    window.hasShadow = false
    // The main display is the first screen, the one with the menu bar; `NSScreen.main` follows the key window.
    if let frame = NSScreen.screens.first?.visibleFrame, window.frame != frame {
      window.setFrame(frame, display: true)
    }
  }
}
