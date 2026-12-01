//
//  TestWindow.swift
//  MedalWall
//
//  Created by Quien on 2026-12-01.
//

import Testing
import UIKit

/// A window on the test host's scene for a stub's sheets to present over; it is never shown.
/// iOS 26 deprecates a window made without a scene.
@MainActor
func makeTestWindow() throws -> UIWindow {
  let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
  return UIWindow(windowScene: scene)
}
