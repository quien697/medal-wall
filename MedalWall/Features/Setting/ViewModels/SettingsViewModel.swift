//
//  SettingsViewModel.swift
//  MedalWall
//
//  Created by Quien on 2026-11-25.
//

import UIKit

/// `@MainActor` spelled out: the app target already defaults to it, but this file is also compiled
/// into the test module, which doesn't, and `UserManager` is main-actor.
@MainActor
@Observable
final class SettingsViewModel {
  // MARK: - Properties
  var error: AppError?
  /// The window Apple's and Google's sheets present over.
  private let presentingWindow: @MainActor () -> UIWindow?

  // MARK: - Init
  init(presentingWindow: @escaping @MainActor () -> UIWindow? = SettingsViewModel.keyWindow) {
    self.presentingWindow = presentingWindow
  }

  // MARK: - Functions
  /// Deletes the account once the user has confirmed, with Apple's and Google's sheets over
  /// the app's window, and holds what went wrong in `error`.
  func deleteAccount(userManager: UserManager) async {
    do {
      try await userManager.deleteAccount(presenting: presentingWindow())
    } catch {
      self.error = error as? AppError ?? .accountDeleteFailed
    }
  }

  /// The foreground scene's key window.
  static func keyWindow() -> UIWindow? {
    let windowScene =
      UIApplication.shared.connectedScenes.first(where: {
        $0.activationState == .foregroundActive
      }) as? UIWindowScene
    return windowScene?.windows.first(where: { $0.isKeyWindow })
  }
}
